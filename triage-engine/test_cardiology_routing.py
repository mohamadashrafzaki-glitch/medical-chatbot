"""BOT-FUSED-005 — deterministic fused-layer routing tests.

Verifies that _route_specialty consults the fused symptom index + curated
overrides so cardiac and vascular presentations route correctly through the
deterministic (no-LLM) path, and that the module imports with the CSV present.
"""

from triage_graph import (
    _route_specialty,
    FUSED_SYMPTOM_SPECIALTY,
)


def test_palpitations_route_to_cardiology():
    specialty, _urgency = _route_specialty(["palpitations", "lightheadedness"])
    assert specialty == "Cardiology"


def test_peripheral_edema_dyspnea_route_to_cardiology():
    specialty, _urgency = _route_specialty(["peripheral edema", "exertional dyspnea"])
    assert specialty == "Cardiology"


def test_angina_routes_to_cardiology():
    specialty, _urgency = _route_specialty(["angina pectoris"])
    assert specialty == "Cardiology"


def test_claudication_cold_toes_route_to_vascular_surgery():
    specialty, _urgency = _route_specialty(
        ["intermittent claudication", "cold toes"]
    )
    assert specialty == "Vascular Surgery"


def test_fused_index_loaded_with_csv_present():
    # CSV ships alongside the engine — index must be non-empty on import.
    assert len(FUSED_SYMPTOM_SPECIALTY) > 0


if __name__ == "__main__":
    test_palpitations_route_to_cardiology()
    test_peripheral_edema_dyspnea_route_to_cardiology()
    test_angina_routes_to_cardiology()
    test_claudication_cold_toes_route_to_vascular_surgery()
    test_fused_index_loaded_with_csv_present()
    print("ALL TESTS PASSED")
