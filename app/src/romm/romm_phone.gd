class_name RommPhone
## The page a phone shows while Uchii connects to the player's RomM server. It
## loads itself again until there is nothing left to wait for.


## `[what the page says, seconds until it looks again]`, 0 for never. `form` is
## the form for another try.
static func page(pair: RommPair, form: String) -> Array:
	match pair.state:
		"looking":
			return ["<h1>Looking for your server</h1><p>This can take a moment.</p>", 1]
		"waiting":
			var plain := "<p>%s</p>" % RommWords.PLAIN if RommAddress.is_plain(pair.link) else ""
			return ["<h1>Found it</h1><p>Sign in on your server if it asks, and approve Uchii there.</p>%s<p><a class='go' href='%s' target='_blank' rel='noreferrer'>Approve on RomM</a></p>" % [plain, pair.link.xml_escape(true)], 3]
		"ok":
			return ["<h1>Connected</h1><p>You can close this page and go back to Uchii.</p>", 0]
		"":
			return ["<h1>Stopped</h1><p>Enter the address again to go on.</p>" + form, 0]
	return ["<h1>%s</h1><p>%s</p>%s" % [RommWords.short(pair.state).xml_escape(true), RommWords.long(pair.state).xml_escape(true), form], 0]
