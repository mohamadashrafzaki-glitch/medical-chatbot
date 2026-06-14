"""Graph-branch tests — emergency gate, mid-loop red flag, max-loop cap.

Drives the compiled LangGraph end-to-end with scripted answers (resumed via
Command) and asserts on the terminal state, replacing the print-only harness
that used to live in test_branches.py.
"""

from langgraph.types import Command

from triage_graph import MAX_LOOPS, build_triage_graph

# Hard ceiling on resume cycles so a regression can never hang the suite.
_RESUME_SAFETY_CAP = MAX_LOOPS + 5


def _run(label, first, answers):
    """Invoke the graph, answering each interrupt from `answers` (then a
    neutral fallback). Returns (final_state, interrupt_count)."""
    app = build_triage_graph()
    cfg = {"configurable": {"thread_id": label}}
    state = app.invoke(
        {"user_input": first, "conversation": [first], "loop_count": 0, "extracted": {}},
        config=cfg,
    )
    i = 0
    while "__interrupt__" in state:
        assert i < _RESUME_SAFETY_CAP, f"[{label}] graph never terminated"
        reply = answers[i] if i < len(answers) else "nothing else"
        i += 1
        state = app.invoke(Command(resume=reply), config=cfg)
    return state, i


def test_emergency_at_entry_halts_immediately():
    state, interrupts = _run(
        "EMERGENCY", "I have crushing chest pain and shortness of breath", []
    )
    assert state.get("outcome") == "emergency"
    assert state.get("specialty") == "Emergency Department"
    assert state.get("urgency") == "immediate"
    assert state.get("red_flag") is True
    assert state.get("red_flag_reason")  # trigger phrase recorded
    assert interrupts == 0  # gate fires before any diagnostic question


def test_red_flag_surfaced_mid_loop_escalates():
    state, interrupts = _run(
        "MIDLOOP_FLAG", "I feel a bit dizzy", ["sudden numbness on one side"]
    )
    assert state.get("outcome") == "emergency"
    assert state.get("specialty") == "Emergency Department"
    assert state.get("urgency") == "immediate"
    assert state.get("red_flag_reason") == "sudden numbness"
    assert interrupts >= 1  # at least one diagnostic question was asked first


def test_vague_symptoms_terminate_within_loop_cap():
    state, _interrupts = _run(
        "MAXLOOP", "I feel unwell", ["not sure", "a few days", "no"]
    )
    assert state.get("outcome") == "triaged"
    assert state.get("loop_count") <= MAX_LOOPS  # hard cap honoured
    assert state.get("specialty")  # still routed somewhere despite vagueness
    assert state.get("urgency")


def test_bare_chest_pain_without_descriptor_clarifies_not_immediate():
    # No confirming descriptor in the utterance → the gate must ASK (conditional
    # clarify), not halt; a benign clarify answer must NOT escalate to emergency.
    # Guards against over-triage from the in-message confirmation shortcut.
    state, interrupts = _run(
        "BARE_CHEST", "I have chest pain",
        ["no, it is just sore when I press on it", "no"],
    )
    assert interrupts >= 1                         # a clarify round happened
    assert state.get("outcome") != "emergency"     # benign answer did not escalate


def test_in_message_descriptor_escalates_immediately():
    # Descriptor present in the FIRST message → escalate with zero interrupts.
    state, interrupts = _run("CRUSHING", "I have crushing chest pain", [])
    assert state.get("outcome") == "emergency"
    assert state.get("red_flag") is True
    assert interrupts == 0


if __name__ == "__main__":
    test_emergency_at_entry_halts_immediately()
    test_red_flag_surfaced_mid_loop_escalates()
    test_vague_symptoms_terminate_within_loop_cap()
    test_bare_chest_pain_without_descriptor_clarifies_not_immediate()
    test_in_message_descriptor_escalates_immediately()
    print("ALL TESTS PASSED")
