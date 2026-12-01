///|
pub fn fibonacci(n : Int32) -> Int32 {
  if n < 2 {
    n
  } else {
    fibonacci(n - 1) + fibonacci(n - 2)
  }
}
