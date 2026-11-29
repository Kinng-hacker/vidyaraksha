# Date Format Convention

Human-facing dates in guides, reports, test expectations, and query output use `DD-MM-YYYY` (for example, `01-04-2027`).

PostgreSQL stores `date` values without a display format. SQL migrations and seeds use typed ISO literals such as `DATE '2027-04-01'` to remain unambiguous regardless of session `DateStyle`. To display a database date in the project convention, use `to_char(date_column, 'DD-MM-YYYY')`.
