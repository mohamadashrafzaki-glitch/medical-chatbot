"""Regression tests for the Phase-1 collection re-ask loop.

The bug: when a scalar answer (severity/duration) could not be parsed, the
deterministic question ladder re-selected the identical question every turn,
so the patient saw "How would you rate the severity ..." up to MAX_LOOPS (12)
times before the cap forced an exit. The fix asks each collection question at
most once (asked_collection dedup) and relaxes intake_router's severity gate to
one-shot, so the conversation ADVANCES instead of looping.

These drive the compiled graph end-to-end with the deterministic offline stub
(no Ollama in CI) and answers that the stub cannot parse, asserting that no
single question is emitted more than once and the session still terminates.
"""

from langgraph.types import Command

from triage_graph import MAX_LOOPS, MAX_TARGET_QUESTIONS, build_triage_graph

_RESUME_SAFETY_CAP = MAX_LOOPS + MAX_TARGET_QUESTIONS + 5

_SEVERITY_Q = "rate the severity"            # substring of the en severity prompt
_ACCOMPANYING_Q = "any other symptoms"       # substring of the en breadth prompt


def _run_capture(label, first, answers):
    """Run the graph, recording each question surfaced at an interrupt.

    Returns (final_state, [questions_asked_in_order])."""
    app = build_triage_graph()
    cfg = {"configurable": {"thread_id": label}}
    state = app.invoke(
        {"user_input": first, "conversation": [first], "loop_count": 0, "extracted": {}},
        config=cfg,
    )
    questions = []
    i = 0
    while "__interrupt__" in state:
        assert i < _RESUME_SAFETY_CAP, f"[{label}] graph never terminated: {questions}"
        questions.append(state["__interrupt__"][0].value.get("question"))
        reply = answers[i] if i < len(answers) else "i really cannot say"
        i += 1
        state = app.invoke(Command(resume=reply), config=cfg)
    return state, questions


def _count(questions, needle):
    return sum(1 for q in questions if q and needle in q.lower())


def test_unparseable_severity_is_asked_exactly_once_not_looped():
    # "no" ends breadth; every following answer is unparseable for severity.
    state, qs = _run_capture(
        "SEV_NOLOOP",
        "I have a headache",
        ["no", "it is hard to put into words", "i really cannot describe it",
         "no idea honestly", "cannot tell"],
    )
    sev = _count(qs, _SEVERITY_Q)
    # Asked once (mustNotRegress: severity IS still solicited) and never repeated.
    assert sev == 1, f"severity asked {sev}x (expected exactly 1): {qs}"
    assert state.get("outcome") == "triaged"
    assert state.get("loop_count") <= MAX_LOOPS


def test_no_collection_question_repeats_on_all_vague_answers():
    state, qs = _run_capture(
        "VAGUE_NOLOOP",
        "I have a headache",
        ["no", "dunno", "not sure", "hard to say", "cannot tell", "no clue"],
    )
    # The decisive anti-loop assertion: with a concrete symptom present, no single
    # question text is ever surfaced more than once.
    from collections import Counter
    counts = Counter(q for q in qs if q)
    worst_q, worst_n = counts.most_common(1)[0]
    assert worst_n == 1, f"question repeated {worst_n}x — loop still present: {worst_q!r} in {qs}"
    assert state.get("outcome") == "triaged"


def test_numeric_pain_scale_fills_severity():
    # "8 out of 10" must be captured by the broadened stub, so severity is never
    # re-asked and routing can fast-track on the rating.
    state, qs = _run_capture(
        "SCALE", "I have a headache", ["no", "8 out of 10", "no"],
    )
    assert _count(qs, _SEVERITY_Q) <= 1, qs
    assert state.get("extracted", {}).get("severity") == "severe"
    assert state.get("outcome") == "triaged"


def test_verbose_negation_ends_breadth_not_infinite_loop():
    # [REC-BOT-LOOP-NOCONVERGE] Real users answer "any other symptoms?" with a
    # verbose negation, not a bare "no". Before the fix these (>8 words and/or a
    # hallucinated symptom) never tripped _detect_no_more, so the breadth question
    # repeated forever. Drive the exact phrasings that hung the live recording.
    state, qs = _run_capture(
        "VERBOSE_NEG",
        "I have chest pain and shortness of breath",
        [
            "It started an hour ago and spreads to my left arm",
            "No, what should I do and which doctor do I need",
            "No other symptoms. Which specialist should I book",
        ],
    )
    from collections import Counter
    counts = Counter(q for q in qs if q)
    if counts:
        worst_q, worst_n = counts.most_common(1)[0]
        assert worst_n <= 1, f"breadth question repeated {worst_n}x — loop still present: {worst_q!r} in {qs}"
    # The bug was NON-TERMINATION (breadth repeats forever). Either a normal
    # triage routing OR an emergency escalation is a valid terminal outcome — the
    # decisive assertion is that the conversation CONCLUDES.
    assert state.get("outcome") in ("triaged", "emergency"), f"never terminated: {qs} outcome={state.get('outcome')}"


def test_leading_no_in_long_reply_terminates():
    # A leading bare negation in a >8-word reply (over _detect_no_more's cap)
    # must still end breadth via _is_explicit_no_more.
    state, qs = _run_capture(
        "LEADING_NO_LONG",
        "I have a headache",
        ["No I really do not have anything else to mention at all"],
    )
    assert state.get("outcome") == "triaged", f"never terminated: {qs}"


if __name__ == "__main__":
    test_unparseable_severity_is_asked_exactly_once_not_looped()
    test_no_collection_question_repeats_on_all_vague_answers()
    test_numeric_pain_scale_fills_severity()
    test_verbose_negation_ends_breadth_not_infinite_loop()
    test_leading_no_in_long_reply_terminates()
    print("ALL COLLECTION-LOOP TESTS PASSED")
