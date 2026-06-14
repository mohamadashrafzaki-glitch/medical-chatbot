"""Clinical-safety regression tests for the deterministic triage engine.

Covers three patient-safety fixes:

  BUG-TRIAGE-REDFLAG-001  chest pain + diaphoresis must escalate to the
                          emergency path (ACS hallmark sign).
  BUG-TRIAGE-ROUTE-002    chest pain + headache must route to Cardiology,
                          not Neurology (acute cardiovascular > neurology).
  BUG-TRIAGE-AURA-003     a YES/NO answer to a targeted follow-up must persist
                          the canonical matrix KEY (never the human display
                          phrase), so the display phrase cannot reverse-map to
                          an unrelated key during scoring and drift specialty.

Run deterministically (no Ollama):  set TRIAGE_SKIP_OLLAMA=1 && python -m pytest -q
"""

from triage_graph import (
    conditional_red_flag_gate_node,
    emergency_halt_node,
    targeted_evaluate_node,
    _route_specialty,
    _canonical_symptom_key,
    _normalize_to_matrix_key,
    _SPECIALTY_PRIORITY,
)


# ---------------------------------------------------------------------------
# FIX 1 — BUG-TRIAGE-REDFLAG-001: chest pain + diaphoresis escalates.
# ---------------------------------------------------------------------------

def test_chest_pain_with_diaphoresis_fires_red_flag_en():
    # Arrange
    state = {"user_input": "I have chest pain and a lot of sweating",
             "detected_language": "en"}
    # Act
    result = conditional_red_flag_gate_node(state)
    # Assert — in-message diaphoresis escalates immediately, no clarify round.
    assert result["red_flag"] is True
    assert result["pending_clarification"] is None


def test_chest_pain_with_cold_sweat_fires_red_flag_en():
    state = {"user_input": "chest pain with cold sweat", "detected_language": "en"}
    result = conditional_red_flag_gate_node(state)
    assert result["red_flag"] is True


def test_chest_pain_diaphoresis_reaches_emergency_outcome():
    # Arrange — gate confirms the red flag.
    gate = conditional_red_flag_gate_node(
        {"user_input": "chest pain and clammy diaphoresis", "detected_language": "en"}
    )
    assert gate["red_flag"] is True
    # Act — emergency_halt_node emits the terminal escalation directive.
    halt = emergency_halt_node({"red_flag_reason": gate.get("red_flag_reason")})
    # Assert
    assert halt["outcome"] == "emergency"
    assert halt["specialty"] == "Emergency Department"
    assert halt["urgency"] == "immediate"


def test_chest_pain_diaphoresis_arabic_confirmation_triggers_present():
    # The AR confirmation-trigger set for chest pain must include diaphoresis terms
    # so a descriptor-in-message AR utterance escalates via the conditional entry.
    from triage_graph import CONDITIONAL_RED_FLAG_DICTIONARY
    ar = CONDITIONAL_RED_FLAG_DICTIONARY["chest pain"].confirmation_triggers_ar
    en = CONDITIONAL_RED_FLAG_DICTIONARY["chest pain"].confirmation_triggers_en
    assert "تعرق" in ar and "عرق بارد" in ar and "تعرق غزير" in ar
    assert {"diaphoresis", "sweating", "cold sweat", "clammy", "perspiration"} <= set(en)


def test_bare_chest_pain_still_asks_clarification():
    # No descriptor → must NOT auto-escalate; falls through to the clarify round.
    state = {"user_input": "I have some chest pain", "detected_language": "en"}
    result = conditional_red_flag_gate_node(state)
    assert result["red_flag"] is False
    assert result["pending_clarification"] is not None


# ---------------------------------------------------------------------------
# FIX 2 — BUG-TRIAGE-ROUTE-002: chest pain + headache routes to Cardiology.
# ---------------------------------------------------------------------------

def test_chest_pain_and_headache_routes_to_cardiology():
    specialty, _urgency = _route_specialty(["chest pain", "headache"])
    assert specialty == "Cardiology"


def test_chest_pain_and_headache_order_independent():
    # Routing must not depend on the order symptoms are extracted in.
    specialty, _urgency = _route_specialty(["headache", "chest pain"])
    assert specialty == "Cardiology"


def test_cardiology_and_vascular_outrank_neurology_in_priority():
    rank = {sp: i for i, sp in enumerate(_SPECIALTY_PRIORITY)}
    assert rank["Cardiology"] < rank["Neurology"]
    assert rank["Vascular Surgery"] < rank["Neurology"]


def test_route_does_not_regress_endocrine_before_general_practice():
    rank = {sp: i for i, sp in enumerate(_SPECIALTY_PRIORITY)}
    assert rank["Endocrinology"] < rank["General Practice"]
    specialty, _urgency = _route_specialty(["unexplained weight loss", "excessive thirst"])
    assert specialty == "Endocrinology"


def test_route_does_not_regress_curated_routes():
    assert _route_specialty(["palpitations", "lightheadedness"])[0] == "Cardiology"
    assert _route_specialty(["intermittent claudication", "cold toes"])[0] == "Vascular Surgery"


# ---------------------------------------------------------------------------
# FIX 3 — BUG-TRIAGE-AURA-003: store canonical KEY, not the display phrase.
# ---------------------------------------------------------------------------

def test_display_phrase_reverse_maps_to_aura_key():
    # Pre-condition for the bug: the verbose display phrase DOES word-boundary
    # match the canonical key "aura" during scoring.
    assert _normalize_to_matrix_key("visual disturbances or aura before symptoms") == ["aura"]


def test_canonical_resolver_maps_display_phrase_to_key():
    assert _canonical_symptom_key("visual disturbances or aura before symptoms") == "aura"
    # Already-canonical keys pass through unchanged.
    assert _canonical_symptom_key("aura") == "aura"
    assert _canonical_symptom_key("chest pain") == "chest pain"


def test_yes_answer_stores_canonical_key_not_display_phrase():
    # Arrange — the targeted question was about "aura" (display phrase staged).
    state = {
        "current_question_symptom": "visual disturbances or aura before symptoms",
        "user_input": "yes",
        "detected_language": "en",
        "confirmed_symptoms": [],
        "denied_symptoms": [],
        "asked_questions": [],
        "extracted": {"symptoms": ["chest pain"]},
    }
    # Act
    out = targeted_evaluate_node(state)
    # Assert — canonical key is stored; display phrase is NOT.
    assert "aura" in out["confirmed_symptoms"]
    assert "visual disturbances or aura before symptoms" not in out["confirmed_symptoms"]


def test_no_answer_stores_canonical_key_not_display_phrase():
    state = {
        "current_question_symptom": "visual disturbances or aura before symptoms",
        "user_input": "no",
        "detected_language": "en",
        "confirmed_symptoms": [],
        "denied_symptoms": [],
        "asked_questions": [],
        "extracted": {"symptoms": ["chest pain"]},
    }
    out = targeted_evaluate_node(state)
    assert "aura" in out["denied_symptoms"]
    assert "visual disturbances or aura before symptoms" not in out["denied_symptoms"]


def test_yes_to_aura_with_chest_pain_does_not_force_neurology():
    # The whole point: answering the bot's own aura follow-up while chest pain is
    # present must NOT drift the patient away from Cardiology to Neurology.
    state = {
        "current_question_symptom": "visual disturbances or aura before symptoms",
        "user_input": "yes",
        "detected_language": "en",
        "confirmed_symptoms": [],
        "denied_symptoms": [],
        "asked_questions": [],
        "extracted": {"symptoms": ["chest pain"]},
    }
    out = targeted_evaluate_node(state)
    routed, _urgency = _route_specialty(["chest pain"] + out["confirmed_symptoms"])
    assert routed == "Cardiology"


if __name__ == "__main__":
    import sys
    import pytest

    sys.exit(pytest.main([__file__, "-q"]))
