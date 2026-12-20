import argparse
import json
import os
from datetime import datetime

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
AGENTS_DIR = os.path.join(BASE_DIR, "dashboard", "agents")


def update_agent(
    agent_id: str,
    name: str | None = None,
    order: int | None = None,
    accent: str | None = None,
    style_id: str | None = None,
    tech: str | None = None,
    inspirations: str | None = None,
    phase: str | None = None,
    status: str | None = None,
    working_on: str | None = None,
    waiting_for: list[str] | None = None,
    critique_notes: str | None = None,
    images: list[dict] | None = None,
) -> str:
    os.makedirs(AGENTS_DIR, exist_ok=True)
    target = os.path.join(AGENTS_DIR, f"{agent_id}.json")
    data: dict = {"id": agent_id}
    if os.path.isfile(target):
        try:
            with open(target, "r", encoding="utf-8") as f:
                loaded = json.load(f)
                if isinstance(loaded, dict):
                    data.update(loaded)
        except Exception:
            pass

    if name is not None:
        data["name"] = name
    if order is not None:
        data["order"] = order
    if accent is not None:
        data["accent"] = accent
    if style_id is not None:
        data["style_id"] = style_id
    if tech is not None:
        data["tech"] = tech
    if inspirations is not None:
        data["inspirations"] = inspirations
    if phase is not None:
        data["phase"] = phase
    if status is not None:
        data["status"] = status
    if working_on is not None:
        data["working_on"] = working_on
    if waiting_for is not None:
        data["waiting_for"] = waiting_for
    if critique_notes is not None:
        data["critique_notes"] = critique_notes
    if images is not None:
        data["images"] = images

    data["updated_at"] = datetime.now().strftime("%Y-%m-%d %H:%M:%S")

    tmp_path = f"{target}.{os.getpid()}.tmp"
    with open(tmp_path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
    os.replace(tmp_path, target)
    return target


def main() -> None:
    parser = argparse.ArgumentParser(description="Atomowa aktualizacja statusu podagenta na dashboardzie")
    parser.add_argument("agent_id")
    parser.add_argument("--name")
    parser.add_argument("--order", type=int)
    parser.add_argument("--accent")
    parser.add_argument("--style-id")
    parser.add_argument("--tech")
    parser.add_argument("--inspirations")
    parser.add_argument("--phase")
    parser.add_argument("--status", choices=["working", "critique", "done", "error"])
    parser.add_argument("--working-on")
    parser.add_argument("--waiting-for", help="Lista po przecinku (pusta = wyczyść)")
    parser.add_argument("--critique-notes")
    parser.add_argument("--images-json", help="JSON array obrazów do przypisania")
    args = parser.parse_args()

    waiting_list = None
    if args.waiting_for is not None:
        waiting_list = [w.strip() for w in args.waiting_for.split(",") if w.strip()]

    images_list = None
    if args.images_json is not None:
        images_list = json.loads(args.images_json)

    path = update_agent(
        agent_id=args.agent_id,
        name=args.name,
        order=args.order,
        accent=args.accent,
        style_id=args.style_id,
        tech=args.tech,
        inspirations=args.inspirations,
        phase=args.phase,
        status=args.status,
        working_on=args.working_on,
        waiting_for=waiting_list,
        critique_notes=args.critique_notes,
        images=images_list,
    )
    print(f"UPDATED: {path}")


if __name__ == "__main__":
    main()
