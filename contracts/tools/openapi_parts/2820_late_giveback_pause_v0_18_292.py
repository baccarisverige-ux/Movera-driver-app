# Runs inside tools/gen_openapi.py in name order with its globals (rule 25 split). v0.18.292 (job W1-11): too many late
# give-backs pause new booked rides, on the server (contract.json#bookLater.driver.latePause).
_LP = C["bookLater"]["driver"]["latePause"]
S["DriverReservations"]["properties"]["latePause"] = {"type": "boolean", "default": RD["latePause"], "description": "v0.18.292: " + _LP["setting"]}
S["LateEta"]["description"] += " v0.18.292: " + C["bookedTakeBack"]["notUsed"].split(": ", 1)[1]
_LPP = S["DriverReservationPage"]["properties"]
_LPP["pausedUntil"] = {**ref("Timestamp"), "description": "v0.18.292: only while a pause runs: when he can take booked rides again. " + _LP["pause"]}
_LPP["lateCancels"] = {"type": "integer", "minimum": 0, "description": "v0.18.292: only while reservations.latePause is on: his late cancels within lateCancelPeriodDays now. " + _LP["counts"]}
PATHS["/driver/reservations"]["get"]["description"] += " v0.18.292: " + _LP["page"]
PATHS["/driver/reservations/{tripId}/accept"]["post"]["description"] += " v0.18.292: " + _LP["effect"]
