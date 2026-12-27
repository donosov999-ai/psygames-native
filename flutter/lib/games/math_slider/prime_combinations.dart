class PrimeCombinations {
  static const inputLimit = 999;
  static const maximum = 12;

  static List<int> generate(List<int> numbers) {
    if (numbers.length != 4 ||
        numbers.any((value) => value.abs() > inputLimit)) {
      return const [];
    }
    final primes = <int>{};
    for (var first = 0; first < numbers.length; first++) {
      for (var second = first + 1; second < numbers.length; second++) {
        for (var subtract = 0; subtract < numbers.length; subtract++) {
          if (subtract == first || subtract == second) continue;
          final total = numbers[first] + numbers[second] - numbers[subtract];
          if (_isPrime(total)) primes.add(total);
        }
      }
    }
    return primes.toList()..sort();
  }

  static bool _isPrime(int value) {
    if (value < 2) return false;
    for (var divisor = 2; divisor * divisor <= value; divisor++) {
      if (value % divisor == 0) return false;
    }
    return true;
  }
}
