"""QA-003/QA-029: choose a period with the mouse. Two months side by side, quick choices, no typing needed.

The date rules are plain functions (tested without a window); the dialog only returns a period, it never
starts anything."""
import calendar
from datetime import date, timedelta

MONTHS = {
    "de": ("Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober",
           "November", "Dezember"),
    "en": ("January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
           "November", "December"),
}
WEEKDAYS = {"de": ("Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"), "en": ("Su", "Mo", "Tu", "We", "Th", "Fr", "Sa")}
FIRST = {"de": 0, "en": 6}  # first day of the week as in date.weekday()
TEXT = {
    "de": dict(title="Zeitraum wählen", today="Heute", yesterday="Gestern", this_week="Diese Woche",
               last_week="Letzte Woche", this_month="Dieser Monat", last_month="Letzter Monat",
               apply="Übernehmen", cancel="Abbrechen", pick_end="%s – Enddatum wählen", days="%s · %d Tage",
               day="%s · 1 Tag"),
    "en": dict(title="Choose a period", today="Today", yesterday="Yesterday", this_week="This week",
               last_week="Last week", this_month="This month", last_month="Last month",
               apply="Apply", cancel="Cancel", pick_end="%s – choose the end date", days="%s · %d days",
               day="%s · 1 day"),
}
PRESETS = ("today", "yesterday", "this_week", "last_week", "this_month", "last_month")
FIRST_YEAR = 2004


def shift(year, month, by):
    index = year * 12 + month - 1 + by
    return index // 12, index % 12 + 1


def weeks(year, month, lang):
    """The month as rows of seven dates; None where the day belongs to a neighbouring month."""
    return [[d if d.month == month else None for d in row]
            for row in calendar.Calendar(FIRST[lang]).monthdatescalendar(year, month)]


def preset(name, today, lang):
    """(first, last) day of a quick choice; a running week or month ends today."""
    week = today - timedelta(days=(today.weekday() - FIRST[lang]) % 7)
    month = today.replace(day=1)
    if name == "today":
        return today, today
    if name == "yesterday":
        return today - timedelta(days=1), today - timedelta(days=1)
    if name == "this_week":
        return week, today
    if name == "last_week":
        return week - timedelta(days=7), week - timedelta(days=1)
    if name == "this_month":
        return month, today
    if name == "last_month":
        last = month - timedelta(days=1)
        return last.replace(day=1), last
    raise ValueError(name)


def click(start, end, day):
    """The next (start, end) after a click: first click starts, second one ends, a third starts again."""
    if start is None or end is not None:
        return day, None
    return (day, start) if day < start else (start, day)


def day_text(day, lang):
    name = MONTHS[lang][day.month - 1]
    return f"{day.day}. {name} {day.year}" if lang == "de" else f"{name} {day.day}, {day.year}"


def period_text(start, end, lang):
    return day_text(start, lang) if start == end else f"{day_text(start, lang)} – {day_text(end, lang)}"


class PeriodDialog:
    """Modal calendar. on_apply(first, last) is called with two dates; closing it changes nothing."""

    def __init__(self, app, colors, on_apply, start=None, end=None, *, hint=None, today=None):
        self.app, self.C, self.on_apply = app, colors, on_apply
        self.lang = app.lang()
        self.text = TEXT[self.lang]
        self.today = today or date.today()
        self.start, self.end = start, end
        self.year, self.month = shift(*((end or self.today).timetuple()[:2]), -1)
        tk, C, px = app.tk, colors, app.px
        self.window = tk.Toplevel(app.root, bg=C["panel"])
        self.window.title(self.text["title"])
        self.window.transient(app.root)
        self.window.resizable(False, False)
        self.cell = (px(38), px(32))
        body = tk.Frame(self.window, bg=C["panel"])
        body.pack(fill="both", padx=px(16), pady=(px(16), 0))
        quick = tk.Frame(body, bg=C["panel"])
        quick.pack(side="left", fill="y", padx=(0, px(16)))
        self.presets = {}
        for name in PRESETS:
            button = app.Button(quick, self.text[name], lambda n=name: self.choose_preset(n), "default", app.f_small)
            button.pack(fill="x", pady=(0, px(6)))
            self.presets[name] = button
        months = tk.Frame(body, bg=C["panel"])
        months.pack(side="left")
        bar = tk.Frame(months, bg=C["panel"])
        bar.pack(fill="x", pady=(0, px(8)))
        app.Button(bar, "‹", lambda: self.move(-1), "default", app.f_bold).pack(side="left")
        self.next = app.Button(bar, "›", lambda: self.move(1), "default", app.f_bold)
        self.next.pack(side="right")
        middle = tk.Frame(bar, bg=C["panel"])
        middle.pack()
        self.month_box = app.ttk.Combobox(middle, state="readonly", style="Dark.TCombobox", font=app.f_body,
                                          width=11, values=MONTHS[self.lang])
        self.month_box.pack(side="left", padx=(0, px(6)))
        self.years = list(range(self.today.year, FIRST_YEAR - 1, -1))
        self.year_box = app.ttk.Combobox(middle, state="readonly", style="Dark.TCombobox", font=app.f_body,
                                         width=6, values=self.years)
        self.year_box.pack(side="left")
        for box in (self.month_box, self.year_box):
            box.bind("<<ComboboxSelected>>", lambda _e: self.jump())
        grids = tk.Frame(months, bg=C["panel"])
        grids.pack()
        self.grids = []
        w, h = self.cell
        for index in range(2):
            canvas = tk.Canvas(grids, width=w * 7, height=h * 8, bg=C["panel"], highlightthickness=0, cursor="hand2")
            canvas.pack(side="left", padx=(0, 0) if index else (0, px(20)))
            canvas.bind("<Button-1>", lambda e, i=index: self.clicked(i, e.x, e.y))
            self.grids.append(canvas)
        self.summary = tk.Label(self.window, bg=C["panel"], fg=C["text"], font=app.f_bold, anchor="w")
        self.summary.pack(fill="x", padx=px(16), pady=(px(10), 0))
        if hint:
            # a fixed wrap width: the label must never widen the dialog or cut its text
            tk.Label(self.window, text=hint, bg=C["panel"], fg=C["muted"], font=app.f_small, anchor="w",
                     justify="left", wraplength=px(640)).pack(fill="x", padx=px(16), pady=(px(4), 0))
        foot = tk.Frame(self.window, bg=C["panel"])
        foot.pack(fill="x", padx=px(16), pady=px(14))
        self.apply_button = app.Button(foot, self.text["apply"], self.apply, "primary", app.f_bold)
        self.apply_button.pack(side="right")
        app.Button(foot, self.text["cancel"], self.window.destroy, "default", app.f_bold).pack(
            side="right", padx=(0, px(8)))
        self.window.bind("<Return>", lambda _e: self.apply())
        self.window.bind("<Escape>", lambda _e: self.window.destroy())
        self.draw()
        self.window.grab_set()
        self.window.focus_set()

    def shown(self):
        return (self.year, self.month), shift(self.year, self.month, 1)

    def move(self, by):
        year, month = shift(self.year, self.month, by)
        # the right month is never later than the current one
        if FIRST_YEAR <= year and shift(year, month, 1) <= (self.today.year, self.today.month):
            self.year, self.month = year, month
        self.draw()

    def jump(self):
        year, month = int(self.year_box.get()), self.month_box.current() + 1
        latest = shift(self.today.year, self.today.month, -1)
        self.year, self.month = min((year, month), latest)
        self.draw()

    def choose_preset(self, name):
        self.start, self.end = preset(name, self.today, self.lang)
        self.year, self.month = shift(self.end.year, self.end.month, -1)
        self.draw()

    def day_at(self, index, x, y):
        w, h = self.cell
        row, column = y // h - 2, x // w
        rows = weeks(*self.shown()[index], self.lang)
        return rows[row][column] if 0 <= row < len(rows) and 0 <= column < 7 else None

    def clicked(self, index, x, y):
        day = self.day_at(index, x, y)
        if day is None or day > self.today:
            return
        self.start, self.end = click(self.start, self.end, day)
        self.draw()

    def apply(self):
        if self.start is None:
            return
        start, end = self.start, self.end or self.start
        self.window.destroy()
        self.on_apply(start, end)

    def draw(self):
        C, app, (w, h) = self.C, self.app, self.cell
        self.month_box.current(self.month - 1)
        self.year_box.set(self.year)
        self.next.set_enabled(shift(self.year, self.month, 1) < (self.today.year, self.today.month))
        for canvas, (year, month) in zip(self.grids, self.shown()):
            canvas.delete("all")
            canvas.create_text(w * 3.5, h / 2, text=f"{MONTHS[self.lang][month - 1]} {year}", fill=C["text"],
                               font=app.f_bold)
            for column, name in enumerate(WEEKDAYS[self.lang]):
                canvas.create_text(w * (column + .5), h * 1.5, text=name, fill=C["muted"], font=app.f_small)
            for row, line in enumerate(weeks(year, month, self.lang), 2):
                for column, day in enumerate(line):
                    if day is None:
                        continue
                    box = (w * column, h * row + 2, w * (column + 1), h * (row + 1) - 2)
                    edge = day in (self.start, self.end)
                    if edge:
                        canvas.create_rectangle(*box, fill=C["accent"], outline="")
                    elif self.start and self.end and self.start < day < self.end:
                        canvas.create_rectangle(*box, fill=C["accent_dim"], outline="")
                    elif day == self.today:
                        canvas.create_rectangle(box[0] + 2, box[1], box[2] - 2, box[3], outline=C["border"])
                    color = C["dark"] if edge else (C["disabled"] if day > self.today else C["text"])
                    canvas.create_text(w * (column + .5), h * (row + .5), text=str(day.day), fill=color,
                                       font=app.f_bold if edge else app.f_body)
        if self.start is None:
            text = ""
        elif self.end is None:
            text = self.text["pick_end"] % day_text(self.start, self.lang)
        else:
            count = (self.end - self.start).days + 1
            label = period_text(self.start, self.end, self.lang)
            text = self.text["day"] % label if count == 1 else self.text["days"] % (label, count)
        self.summary.configure(text=text)
        self.apply_button.set_enabled(self.start is not None)
