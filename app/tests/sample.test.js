// Very minimal test to keep CI stage meaningful
function add(a, b) {
  return a + b;
}

function runTests() {
  const result = add(2, 3);
  if (result !== 5) {
    console.error('Test failed: add(2, 3) should be 5');
    process.exit(1);
  }
  console.log('All tests passed');
}

runTests();