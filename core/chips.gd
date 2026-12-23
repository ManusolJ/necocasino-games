class_name Chips
## Writes amounts of chips the way the casino does.


## 12500 as "12.500".
static func format(amount: int) -> String:
	var digits: String = str(amount)
	var text: String = ""
	while digits.length() > 3:
		text = "." + digits.right(3) + text
		digits = digits.left(-3)

	return digits + text


## An amount with its noun: "1 ficha", "195 fichas".
static func describe(amount: int) -> String:
	return "%s %s" % [format(amount), "ficha" if amount == 1 else "fichas"]


## What a win pays, from hundredths of the entry: 195 as "×1,95", 1950 as "×19,5".
static func describe_multiplier(hundredths: int) -> String:
	var decimals: String = ("%02d" % (hundredths % 100)).rstrip("0")

	return "×%s%s" % [format(hundredths / 100), "," + decimals if decimals else ""]
