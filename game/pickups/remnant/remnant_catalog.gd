extends RefCounted
## The 25 Remnants (D-006): `remnant_id -> {level_id, name, hint, caption, mesh_id}`, 5 per level.
## Names, hints and captions live HERE and nowhere else. The caption is the doctor from the opening (D-013): flat,
## tired, never says sorry. Hints name the true spot: move a Remnant, change its hint.

const CATALOG: Dictionary = {
	&"l1_ration_tag": {"level_id": &"level_1", "name": "Ration tag", "hint": "On the first path, near the start.", "caption": "Two a day. He was saving his for someone.", "mesh_id": "ration_tag"},
	&"l1_boot": {"level_id": &"level_1", "name": "Left boot", "hint": "On the first path, west side.", "caption": "He got this far on one boot.", "mesh_id": "boot"},
	&"l1_wedding_wire": {"level_id": &"level_1", "name": "Copper ring", "hint": "Beside the way out of the level.", "caption": "Gold was for upstairs.", "mesh_id": "wedding_wire"},
	&"l1_work_card": {"level_id": &"level_1", "name": "Work card", "hint": "At the far end of the first path.", "caption": "Night shift. He clocked in. Nobody clocks out.", "mesh_id": "work_card"},
	&"l1_radio_battery": {"level_id": &"level_1", "name": "Warm battery", "hint": "A shut locker with a dead hook.", "caption": "Somebody out here was still listening.", "mesh_id": "radio_battery"},
	&"l2_tin_cup": {"level_id": &"level_2", "name": "Tin cup", "hint": "In the Bazaar, up on the east roofs.", "caption": "I kept meaning to bring it.", "mesh_id": "tin_cup"},
	&"l2_spectacles": {"level_id": &"level_2", "name": "Spectacles", "hint": "On the Plaza, by the way out.", "caption": "She read the label before any of us did.", "mesh_id": "spectacles"},
	&"l2_key_ring": {"level_id": &"level_2", "name": "Eleven keys", "hint": "On the Plaza, along the west side.", "caption": "Eleven doors. All of them open now.", "mesh_id": "key_ring"},
	&"l2_spoon": {"level_id": &"level_2", "name": "Sharp spoon", "hint": "Under the Derrick, south-west.", "caption": "Not for soup.", "mesh_id": "spoon"},
	&"l2_dog_tag": {"level_id": &"level_2", "name": "Blank tag", "hint": "Under the overpass. Bring a hook.", "caption": "We gave him a new number.", "mesh_id": "dog_tag"},
	&"l3_ration_tag": {"level_id": &"level_3", "name": "Spare ration", "hint": "Rampart, behind the west bunker.", "caption": "Last day of the month. He was being careful.", "mesh_id": "ration_tag"},
	&"l3_boot": {"level_id": &"level_3", "name": "Guard's boot", "hint": "Rampart, high on the east side.", "caption": "Polished that morning.", "mesh_id": "boot"},
	&"l3_wedding_wire": {"level_id": &"level_3", "name": "Smaller ring", "hint": "Killing Yard, north bunker roof.", "caption": "The other half of the pair.", "mesh_id": "wedding_wire"},
	&"l3_work_card": {"level_id": &"level_3", "name": "Fitter's card", "hint": "Foundry, far west corner.", "caption": "He fitted two hundred. Then it was his turn.", "mesh_id": "work_card"},
	&"l3_radio_battery": {"level_id": &"level_3", "name": "Flat battery", "hint": "Rampart, behind the sealed plate.", "caption": "They called for help. I was told not to pick up.", "mesh_id": "radio_battery"},
	&"l4_tin_cup": {"level_id": &"level_4", "name": "Dented cup", "hint": "Where the guards slept.", "caption": "Shared by four. Then by three.", "mesh_id": "tin_cup"},
	&"l4_spectacles": {"level_id": &"level_4", "name": "One lens", "hint": "Where the guards kept watch.", "caption": "He saw it stand up. Nobody believed him.", "mesh_id": "spectacles"},
	&"l4_key_ring": {"level_id": &"level_4", "name": "Empty key ring", "hint": "Near the last door they locked.", "caption": "They threw the keys outside first.", "mesh_id": "key_ring"},
	&"l4_spoon": {"level_id": &"level_4", "name": "Bent spoon", "hint": "Near the last hot meal.", "caption": "Dinner was at six. It moved at five.", "mesh_id": "spoon"},
	&"l4_dog_tag": {"level_id": &"level_4", "name": "Double tag", "hint": "Behind the plate nobody opened.", "caption": "They made one out of two. It was my idea.", "mesh_id": "dog_tag"},
	&"l5_ration_tag": {"level_id": &"level_5", "name": "Table four", "hint": "On the way to the tables.", "caption": "He asked what day it was. Every day.", "mesh_id": "ration_tag"},
	&"l5_boot": {"level_id": &"level_5", "name": "Child's boot", "hint": "On the way to the tables.", "caption": "No. Not one of ours. I checked twice.", "mesh_id": "boot"},
	&"l5_wedding_wire": {"level_id": &"level_5", "name": "Cut ring", "hint": "Close to the heart.", "caption": "We had to cut it off. His hand kept growing.", "mesh_id": "wedding_wire"},
	&"l5_work_card": {"level_id": &"level_5", "name": "Doctor's card", "hint": "Close to the heart.", "caption": "Mine. Keep it.", "mesh_id": "work_card"},
	&"l5_radio_battery": {"level_id": &"level_5", "name": "Last battery", "hint": "Behind the last shut door.", "caption": "Enough left for one more tape.", "mesh_id": "radio_battery"},
}
