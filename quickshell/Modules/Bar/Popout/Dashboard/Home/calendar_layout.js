// Calendar month-grid math for the dashboard calendar, fixed to Monday-first weeks and
// parameterized on a base date so today's highlight rolls over at midnight).
//
// getCalendarLayout() always returns a 6x7 array of { day, today } cells:
//   today: 1  — the current day (highlighted)
//   today: 0  — in-month day
//   today: -1 — out-of-month filler (rendered faded)
// `dateObject` is the 1st-of-month anchor of the viewed month (from
// getDateInXMonthsTime) — its day-of-month is always 1, so the actual current
// day must come in as `todayDate` for today-detection.

function checkLeapYear(year) {
    return (
        year % 400 == 0 ||
        (year % 4 == 0 && year % 100 != 0));
}

function getMonthDays(month, year) {
    const leapYear = checkLeapYear(year);
    if ((month <= 7 && month % 2 == 1) || (month >= 8 && month % 2 == 0)) return 31;
    if (month == 2 && leapYear) return 29;
    if (month == 2 && !leapYear) return 28;
    return 30;
}

// Days in the month after/before `month` — derived from getMonthDays with
// year wrap so the parallel rule tables can never drift from the real calendar.
function getNextMonthDays(month, year) {
    return getMonthDays(month == 12 ? 1 : month + 1, month == 12 ? year + 1 : year);
}

function getPrevMonthDays(month, year) {
    return getMonthDays(month == 1 ? 12 : month - 1, month == 1 ? year - 1 : year);
}

// Date object for the first day of the month `x` months from `baseDate`.
function getDateInXMonthsTime(x, baseDate) {
    if (!baseDate)
        baseDate = new Date();

    var targetMonth = baseDate.getMonth() + x;
    var targetYear = baseDate.getFullYear();

    targetYear += Math.floor(targetMonth / 12);
    targetMonth = (targetMonth % 12 + 12) % 12;

    return new Date(targetYear, targetMonth, 1);
}

function getCalendarLayout(dateObject, highlight, todayDate) {
    if (!dateObject) dateObject = new Date();
    if (!todayDate) todayDate = dateObject;
    const day = todayDate.getDate();
    const month = dateObject.getMonth() + 1;
    const year = dateObject.getFullYear();

    // JS days: 0 (Sun) to 6 (Sat) — weeks are Monday-first
    const firstDayJs = 1;

    // Calculate index of the first day of the month using midday for stability
    const firstOfMonth = new Date(year, month - 1, 1, 12, 0, 0);
    const firstOfMonthJsDay = firstOfMonth.getDay();
    const weekdayOfMonthFirst = (firstOfMonthJsDay - firstDayJs + 7) % 7;

    const daysInMonth = getMonthDays(month, year);
    const daysInNextMonth = getNextMonthDays(month, year);
    const daysInPrevMonth = getPrevMonthDays(month, year);

    // Fill
    var monthDiff = (weekdayOfMonthFirst == 0 ? 0 : -1);
    var toFill, dim;
    if (weekdayOfMonthFirst == 0) {
        toFill = 1;
        dim = daysInMonth;
    }
    else {
        toFill = (daysInPrevMonth - (weekdayOfMonthFirst - 1));
        dim = daysInPrevMonth;
    }
    var calendar = [...Array(6)].map(() => Array(7));
    var i = 0, j = 0;
    while (i < 6 && j < 7) {
        calendar[i][j] = {
            "day": toFill,
            "today": ((toFill == day && monthDiff == 0 && highlight) ? 1 : (
                monthDiff == 0 ? 0 : -1
            ))
        };
        // Increment
        toFill++;
        if (toFill > dim) { // Next month?
            monthDiff++;
            if (monthDiff == 0)
                dim = daysInMonth;
            else if (monthDiff == 1)
                dim = daysInNextMonth;
            toFill = 1;
        }
        // Next tile
        j++;
        if (j == 7) {
            j = 0;
            i++;
        }

    }
    return calendar;
}
