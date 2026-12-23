///| Produce independent PDFs in input order; reject the whole batch on any error.

///|
/// Limits: 1..32 records and 64 MiB combined encoded output.
pub fn Form::fill_batch(
  self : Form,
  records : Array[Map[String, Value]],
  complete~ : Bool = false,
  fit_text~ : Bool = false,
) -> Array[Bytes] raise {
  guard records.length() >= 1 && records.length() <= 32 else {
    fail("batch needs 1 to 32 records")
  }
  let result = []
  let mut total = 0L
  for i, values in records {
    let bytes = self.fill(values, complete~, fit_text~) catch {
      e => fail("record \{i+1}: " + e.to_string())
    }
    total = add_to_batch(total, bytes.length(), i + 1)
    result.push(bytes)
  }
  result
}
