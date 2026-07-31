extends Node
## Autoload wallet for in-game coins.

signal balance_changed(balance: int)

const SAVE_PATH := "user://wallet.cfg"
const STARTING_BALANCE := 500

var balance: int = STARTING_BALANCE


func _ready() -> void:
	load_wallet()


func load_wallet() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		balance = int(cfg.get_value("wallet", "balance", STARTING_BALANCE))
	else:
		balance = STARTING_BALANCE
		save_wallet()
	balance_changed.emit(balance)


func save_wallet() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("wallet", "balance", balance)
	cfg.save(SAVE_PATH)


func add(amount: int) -> void:
	balance += amount
	save_wallet()
	balance_changed.emit(balance)


func try_pay(amount: int) -> int:
	var paid := mini(amount, balance)
	balance -= paid
	save_wallet()
	balance_changed.emit(balance)
	return paid


func can_afford_buy_in(denomination: int) -> bool:
	return balance >= denomination * 50
