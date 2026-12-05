/// <reference path="../../pb_data/types.d.ts" />

const MONTH_KEY_PATTERN = /^(\d{4})-(0[1-9]|1[0-2])$/;

function pad2(n) {
  return n < 10 ? "0" + n : String(n);
}

function pad4(n) {
  return String(n).padStart(4, "0");
}

/**
 * Parses a canonical `YYYY-MM` month key and computes its half-open
 * `[startDate, endDate)` PocketBase datetime range.
 *
 * Throws `BadRequestError` when `raw` is not a valid `YYYY-MM` string.
 */
function parseMonthKey(raw) {
  const value = typeof raw === "string" ? raw.trim() : "";
  const match = MONTH_KEY_PATTERN.exec(value);
  if (!match) {
    throw new BadRequestError("Maand moet het formaat JJJJ-MM hebben.");
  }

  const year = parseInt(match[1], 10);
  const month = parseInt(match[2], 10);
  const nextYear = month === 12 ? year + 1 : year;
  const nextMonth = month === 12 ? 1 : month + 1;

  return {
    year,
    month,
    key: `${pad4(year)}-${pad2(month)}`,
    startDate: `${pad4(year)}-${pad2(month)}-01 00:00:00`,
    endDate: `${pad4(nextYear)}-${pad2(nextMonth)}-01 00:00:00`,
  };
}

module.exports = {
  parseMonthKey,
};
