extends RefCounted
## The owner's key for FRIENDS chat (scripts/chat.gd). Owner messages (to every
## player, and the owner's own messages to friends) are signed with the owner's
## private key; every game checks the signature with PUBLIC_KEY, so nobody else
## can send one, even though anyone can post on the public chat server.
##
## The private key is only here locked (AES-256 with a key made from the owner
## code, which is never written anywhere on GitHub). Typing the owner code in
## CODE unlocks it on that device (it's then kept in user://skullrun_chat.cfg).
## CHECK is the salted SHA-256 hash of the code, so a wrong code is turned away fast.

const SALT := "19e11ad68286d219"
const CHECK := "366b5bd8f328eb22bd23bcb09146c54b5c68618a72761d7278a6a92c3aaad133"
const IV := "jQULOqRJy/2DsIHemwg3AQ=="
const LOCKED_KEY := (
	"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" +
	"aGkF2U5nZl7XqAnxvmiNy5LnLldMt43/"
)
const PUBLIC_KEY := """-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAwxPkpBfmqVI3jLo0blDC
zrH1WdsaI5FGIZtBX+fTyEu6MWu9sXYU70v3WNXArozcOpXhja8McaGdFiLvccEC
t6X0FQmM4uOP6R3NSntFXynTbCDaIatyR4YRkgD+/aVzLIakZMfs03pLmWh04Pho
tSdqZqdzUuB+3tffix6Wm3nyPz/Oz4jkWmfhl0yD3FE0psd4yI2jYqGTY34lmnsL
1+tmWHz157LDINhryQfvJIViuHoUnDMbWLUL/ywoI7SBioIBZZH+y3XgBs3G7lo0
65EhKCU72/0JIPmoBqbfhkIbSFWkMfXcHdPNmt6nJ2g79QpVmO/3GWL3V9tDXkmL
VQIDAQAB
-----END PUBLIC KEY-----
"""
