-- NOIR — Active Hyprland Entry Point
local home = os.getenv("HOME")
package.path = home .. "/NOIR/config/hypr/?.lua;" .. package.path

require("monitors")
require("env")
require("input")
require("appearance")
require("animations")
require("rules")
require("keybinds")
require("startup")
