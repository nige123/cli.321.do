from money import fmt


class Invoice:
    def __init__(self, lines):
        # lines: [(description, pence)]
        self.lines = list(lines)

    def total(self):
        return sum(p for _, p in self.lines)

    def render(self):
        rows = [f"{d:<30}{fmt(p):>10}" for d, p in self.lines]
        rows.append(f"{'Total':<30}{fmt(self.total()):>10}")
        return "\n".join(rows)
