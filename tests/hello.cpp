int main() {
  volatile int value = 41;
  return value == 41 ? 0 : 1;
}
