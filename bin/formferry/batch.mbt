///|
async fn batch(
  input : String,
  data : String,
  output : String,
  complete~ : Bool = false,
  font? : Bytes,
  csv~ : Bool = false,
  pairs~ : Bool = false,
  fit_text~ : Bool = false,
) -> Unit {
  guard !@fs.exists(output) else {
    fail("batch output exists; choose a new directory")
  }
  guard @fs.file_size(input) <= 33554432L && @fs.file_size(data) <= 1048576L else {
    fail("PDF or data exceeds input limit")
  }
  let form = @form.Form::open(@fs.read_file(input).binary(), font?)
  let source = @utf8.decode(@fs.read_file(data).binary())
  let records = if csv {
    form.records_from_csv(source)
  } else {
    @form.records_from_text(source)
  }
  let files : Array[(String, Bytes)] = []
  if pairs {
    for pair in form.deliver_batch(records, fit_text~) {
      let stem = record_name(pair.record)
      files.push((stem + ".pdf", pair.editable))
      files.push((stem + "-static.pdf", pair.flattened))
    }
  } else {
    for i, bytes in form.fill_batch(records, complete~, fit_text~) {
      files.push((record_name(i + 1) + ".pdf", bytes))
    }
  }
  let staging = output + ".formferry-part"
  @fs.mkdir(staging, permission=0o700, allow_exist=false)
  let written : Array[String] = []
  errdefer {
    for file in written {
      @fs.remove(file) catch {
        _ => ()
      }
    }
    @fs.rmdir(staging) catch {
      _ => ()
    }
  }
  for (filename, bytes) in files {
    let path = staging + "/" + filename
    let file = @fs.create(path, allow_existing=false, sync=Full)
    written.push(path)
    defer file.close()
    file.write(bytes)
  }
  @fs.rename(staging, output, replace=false)
  println("saved \{files.length()} verified PDFs to \{output}")
}

///|
fn record_name(record : Int32) -> String {
  let digits = record.to_string()
  "0".repeat(4 - digits.length()) + digits
}
