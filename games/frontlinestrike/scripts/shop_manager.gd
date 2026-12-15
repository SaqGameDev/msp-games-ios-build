extends Node
## Shop autoload — ONE non-consumable IAP unlocks the full game.
## Android: official GodotGooglePlayBilling plugin v3.3.0 (Billing Library 9.1.0),
##          driven through its BillingClient wrapper (addons/GodotGooglePlayBilling).
## iOS: InAppStore singleton (Godot's built-in StoreKit plugin).
## No other purchases, no ads, no analytics. If no store singleton exists
## (desktop / web / editor export), purchases are unavailable and the unlock is
## NEVER granted silently — the only exception is a debug unlock in the editor.

signal purchase_completed
signal purchase_failed(message: String)
signal product_info_ready(price_text: String)

const PRODUCT_ID := "com.msp.frontlinestrike.unlock_full_game"

var _client: Node = null ## BillingClient instance (Android), if the singleton exists.
var _ios_store: Object = null ## iOS InAppStore singleton.
var price_text: String = ""

func _ready() -> void:
	if Engine.has_singleton("GodotGooglePlayBilling"):
		_client = BillingClient.new()
		add_child(_client)
		_client.connected.connect(_on_billing_connected)
		_client.connect_error.connect(_on_billing_error)
		_client.query_product_details_response.connect(_on_product_details)
		_client.query_purchases_response.connect(_on_purchases_response)
		_client.on_purchase_updated.connect(_on_purchases_response)
		_client.acknowledge_purchase_response.connect(_on_acknowledged)
		_client.start_connection()
	elif Engine.has_singleton("InAppStore"):
		_ios_store = Engine.get_singleton("InAppStore")
		_ios_store.set_auto_finish_transaction(false)
		_request_ios_product_info()

func _process(_delta: float) -> void:
	# iOS StoreKit delivers results through a pending-event queue: poll it.
	if _ios_store == null:
		return
	while _ios_store.get_pending_event_count() > 0:
		var event: Dictionary = _ios_store.pop_pending_event()
		_handle_ios_event(event)

func is_store_available() -> bool:
	return _client != null or _ios_store != null

func platform_name() -> String:
	if _client != null:
		return "Google Play"
	if _ios_store != null:
		return "App Store"
	return ""

func buy_unlock() -> void:
	if SaveManager.full_game_owned:
		purchase_completed.emit()
		return
	if _client != null:
		var result: Dictionary = _client.purchase(PRODUCT_ID)
		if not result.is_empty() and int(result.get("billing_result", {}).get("response_code", 0)) != 0 and int(result.get("response_code", 0)) != 0:
			purchase_failed.emit("The store could not start this purchase.")
	elif _ios_store != null:
		var result: int = _ios_store.purchase({"product_id": PRODUCT_ID})
		if result != OK:
			purchase_failed.emit("The App Store could not start this purchase.")
	else:
		purchase_failed.emit("Purchases are only available in the Android and iOS builds.")

func restore_purchases() -> void:
	if _client != null:
		_client.query_purchases(BillingClient.ProductType.INAPP)
	elif _ios_store != null:
		_ios_store.restore_purchases()
	else:
		purchase_failed.emit("Restore is only available in the Android and iOS builds.")

# --- Android: Google Play Billing (plugin 3.3.0 API) -------------------------

func _on_billing_connected() -> void:
	_client.query_product_details(PackedStringArray([PRODUCT_ID]), BillingClient.ProductType.INAPP)
	_client.query_purchases(BillingClient.ProductType.INAPP) # Restore an existing unlock on launch.

func _on_billing_error(_response_code: int, _debug_message: String) -> void:
	purchase_failed.emit("Store error. Please check your connection and try again.")

func _collect_dicts(node: Variant, out: Array) -> void:
	if node is Dictionary:
		out.append(node)
		for v in node.values():
			_collect_dicts(v, out)
	elif node is Array:
		for v in node:
			_collect_dicts(v, out)

func _dict_mentions_product(d: Dictionary) -> bool:
	if str(d.get("product_id", "")) == PRODUCT_ID:
		return true
	var products: Variant = d.get("products", null)
	if products is Array and PRODUCT_ID in products:
		return true
	if str(d.get("sku", "")) == PRODUCT_ID:
		return true
	return false

func _on_product_details(response: Dictionary) -> void:
	var dicts: Array = []
	_collect_dicts(response, dicts)
	for d in dicts:
		if _dict_mentions_product(d):
			for key in ["formatted_price", "price", "localized_price", "price_amount_micros"]:
				if d.has(key) and price_text == "":
					price_text = str(d[key])
			var offer: Variant = d.get("one_time_purchase_offer_details", null)
			if offer is Dictionary and price_text == "":
				price_text = str(offer.get("formatted_price", offer.get("formattedPrice", "")))
	if price_text != "":
		product_info_ready.emit(price_text)

func _on_purchases_response(response: Dictionary) -> void:
	var dicts: Array = []
	_collect_dicts(response, dicts)
	for d in dicts:
		if not _dict_mentions_product(d):
			continue
		var state: Variant = d.get("purchase_state", 1)
		var purchased := false
		if state is int:
			purchased = state == 1 # PurchaseState.PURCHASED
		else:
			purchased = str(state).to_upper().contains("PURCHASED") and not str(state).to_upper().contains("UNSPECIFIED")
		if not purchased:
			continue
		var acknowledged: bool = bool(d.get("acknowledged", d.get("is_acknowledged", false)))
		var token := str(d.get("purchase_token", d.get("purchaseToken", "")))
		if not acknowledged and token != "":
			_client.acknowledge_purchase(token)
		_grant_unlock()

func _on_acknowledged(response: Dictionary) -> void:
	var dicts: Array = []
	_collect_dicts(response, dicts)
	for d in dicts:
		if _dict_mentions_product(d):
			_grant_unlock()

# --- iOS: StoreKit -----------------------------------------------------------

func _request_ios_product_info() -> void:
	_ios_store.request_product_info({"product_ids": [PRODUCT_ID]})

func _handle_ios_event(event: Dictionary) -> void:
	var event_type := str(event.get("type", ""))
	if event_type == "product_info":
		var products: Array = event.get("products", [])
		for prod in products:
			if str(prod.get("id", "")) == PRODUCT_ID:
				price_text = str(prod.get("localized_price", ""))
				product_info_ready.emit(price_text)
	elif event_type == "purchase" or event_type == "restore":
		if str(event.get("result", "")) == "ok" and str(event.get("product_id", "")) == PRODUCT_ID:
			_ios_store.finish_transaction(PRODUCT_ID)
			_grant_unlock()
		elif str(event.get("result", "")) == "error":
			purchase_failed.emit("The purchase did not complete.")

# --- Shared ------------------------------------------------------------------

func _grant_unlock() -> void:
	if not SaveManager.full_game_owned:
		SaveManager.set_full_game_owned()
	purchase_completed.emit()

## Editor-only debug helper. Never reachable in an exported build.
func debug_unlock() -> bool:
	if OS.has_feature("editor"):
		_grant_unlock()
		return true
	return false
