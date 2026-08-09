extends Resource
class_name InventoryStackData

## Read-only snapshot entry sent to inventory subscribers.

var item: ItemData
var amount: int


static func create(item_data: ItemData, item_amount: int) -> InventoryStackData:
	var stack := InventoryStackData.new()
	stack.item = item_data
	stack.amount = item_amount
	return stack
