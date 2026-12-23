extends TestCase
## Amounts of chips as the casino writes them.


func test_thousands_are_split_with_dots() -> void:
	assert_eq(Chips.format(0), "0")
	assert_eq(Chips.format(999), "999")
	assert_eq(Chips.format(1000), "1.000")
	assert_eq(Chips.format(1234567), "1.234.567")


func test_a_single_chip_is_singular() -> void:
	assert_eq(Chips.describe(1), "1 ficha")
	assert_eq(Chips.describe(1950), "1.950 fichas")
