from langgraph.types import Command
from triage_graph import build_triage_graph

def run(label, first, answers):
    app = build_triage_graph()
    cfg = {"configurable": {"thread_id": label}}
    st = app.invoke({"user_input": first, "conversation":[first], "loop_count":0, "extracted":{}}, config=cfg)
    i = 0
    while "__interrupt__" in st:
        reply = answers[i] if i < len(answers) else "nothing else"
        i += 1
        st = app.invoke(Command(resume=reply), config=cfg)
    print(f"[{label}] outcome={st.get('outcome')} specialty={st.get('specialty')} urgency={st.get('urgency')} loops={st.get('loop_count')} flag={st.get('red_flag_reason')} diffs={[d['diagnosis'] for d in st.get('differentials',[])]}")

# 1. Emergency at entry
run("EMERGENCY", "I have crushing chest pain and shortness of breath", [])
# 2. Emergency surfaced mid-loop
run("MIDLOOP_FLAG", "I feel a bit dizzy", ["sudden numbness on one side"])
# 3. Max-loop cap (vague, never high confidence)
run("MAXLOOP", "I feel unwell", ["not sure", "a few days", "no"])
