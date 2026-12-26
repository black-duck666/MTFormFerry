///|
/// A completed record and its static rendering share one input position.
pub(all) struct Delivery {
  record : Int32
  editable : Bytes
  flattened : Bytes
}

///|
fn check_batch_count(n : Int32) -> Unit raise {
  guard n >= 1 && n <= 32 else { fail("batch needs 1 to 32 records") }
}

///|
/// Verify both copies before returning any records. The byte budget covers both.
pub fn Form::deliver_batch(
  self : Form,
  records : Array[Map[String, Value]],
  fit_text~ : Bool = false,
) -> Array[Delivery] raise {
  check_batch_count(records.length())
  let result = []
  let mut total = 0L
  for i, values in records {
    let record = i + 1
    let editable = self.fill(values, complete=true, fit_text~) catch {
      e => fail("record \{record}, editable: " + e.to_string())
    }
    total = add_to_batch(total, editable.length(), record)
    let flattened = Form::open(editable).render_static(require_print=true) catch {
      e => fail("record \{record}, static: " + e.to_string())
    }
    total = add_to_batch(total, flattened.length(), record)
    result.push(Delivery::{ record, editable, flattened, })
  }
  result
}

///|
/// Limits: 1..32 records and 64 MiB combined encoded output.
pub fn Form::fill_batch(
  self : Form,
  records : Array[Map[String, Value]],
  complete~ : Bool = false,
  fit_text~ : Bool = false,
) -> Array[Bytes] raise {
  check_batch_count(records.length())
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
