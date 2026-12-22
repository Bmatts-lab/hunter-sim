extends RefCounted
class_name LessonBook
## The words of the safety lessons (see Lessons). Checked against state hunter education material: Texas, Massachusetts,
## Utah, New Jersey, Colorado, Wisconsin, Iowa, Maryland, New York and Virginia.

const LIST := [
	{"id": "guide", "name": "Your first hunt", "what": "a guide walks you through it"},
	{"id": "handling", "name": "Safe gun handling", "what": "8 questions"},
	{"id": "shoot", "name": "Shoot or don't shoot", "what": "12 scenes in the field"},
	{"id": "placement", "name": "Where to aim", "what": "8 scenes in the field, rifle and bow"},
	{"id": "after", "name": "After the shot", "what": "7 questions"},
	{"id": "stand", "name": "Tree stand safety", "what": "8 questions"},
]
const NOT_A_COURSE := "This is practice. It doesn't replace your state's hunter education course."
const END := {
	"shoot": "The four rules behind all of this: treat every gun as loaded, keep the muzzle in a safe direction, keep your finger off the trigger until you mean to shoot, and be sure of your target and what is beyond it.",
	"placement": "The heart and lungs, from the side or a little from behind, at a distance you are sure of. Everything else can wait."}

## at: what the place must be like (see Lessons._place). turn: which way it stands, in degrees: 0 faces you, 90 broadside, 180 away.
const SCENES := {
	"shoot": [
		{"id": "broadside", "at": "hill", "dist": 75, "turn": 90, "shoot": true, "why": "Broadside, standing still, with a hillside behind it to stop the bullet and nothing else in the way. Aim just behind the front leg, a third of the way up the body: that is the heart and lungs."},
		{"id": "skyline", "at": "sky", "dist": 80, "turn": 90, "why": "There is nothing but sky behind this buck. A bullet that misses, or goes right through, keeps going, and you can't see what is over the hill. Wait until it has a slope behind it."},
		{"id": "person", "at": "person", "dist": 75, "turn": 90, "why": "There is another hunter on the slope behind the deer. Look at what is in front of the animal and beyond it before your finger goes near the trigger."},
		{"id": "away", "at": "hill", "dist": 70, "turn": 180, "why": "From behind, the heart and lungs are out of reach. The bullet goes through the hindquarters and the gut, and the deer runs off badly wounded. Wait for it to turn."},
		{"id": "quarter_away", "at": "hill", "dist": 70, "turn": 135, "shoot": true, "why": "Quartering away is a good angle: nothing covers the heart and lungs. Aim a little farther back than usual, so that the bullet drives forward toward the far shoulder."},
		{"id": "doe", "at": "hill", "dist": 70, "turn": 90, "doe": true, "why": "This is a doe, and your tag is for a buck. Be sure of the kind, the sex and the season before you think about the shot. Look with the binoculars: the scope points your rifle at whatever is there."},
		{"id": "herd", "at": "hill", "dist": 70, "turn": 90, "second": true, "why": "Another deer stands right behind the buck. The bullet can go through the first and into the second. Wait until it stands clear."},
		{"id": "facing", "at": "hill", "dist": 75, "turn": 0, "why": "Head-on, the heart and lungs are a small target behind heavy bone, and a shot a little to one side only cripples. Wait: a deer that doesn't know you are there will turn."},
		{"id": "house", "at": "house", "dist": 75, "turn": 90, "why": "There is a cabin right behind it. Never shoot toward buildings, roads or livestock, however good the shot looks."},
		{"id": "running", "at": "flat", "dist": 75, "turn": 90, "run": true, "why": "A running deer is easy to hit badly and hard to hit well. Let it go. Deer often stop to look back, and then you may get a standing shot."},
		{"id": "tree", "at": "tree", "dist": 60, "turn": 90, "why": "The tree covers its chest, so all you can hit is the head, the gut or the hindquarters. A bullet won't go through a trunk to where you want it. Wait for one step."},
		{"id": "far", "at": "hill", "dist": 430, "turn": 90, "why": "That is about 430 yards. Know the farthest you can put every shot into an 8 inch circle, the size of a deer's heart and lungs, and don't shoot past it. For most hunters that is far less than this. Get closer."},
	],
	"placement": [
		{"id": "deer", "at": "hill", "dist": 70, "turn": 90, "shoot": true, "why": "Broadside: just behind the front leg, a third of the way up."},
		{"id": "elk", "at": "hill", "dist": 100, "turn": -90, "sp": "elk", "gun": "rifle3006", "shoot": true, "why": "An elk is several times the size of a deer, but the place is the same: just behind the front leg, a third of the way up."},
		{"id": "deer_away", "at": "hill", "dist": 70, "turn": 130, "shoot": true, "why": "Quartering away: aim farther back, in line with the front leg on the far side."},
		{"id": "bow", "at": "hill", "dist": 25, "turn": 90, "gun": "bow_compound", "shoot": true, "why": "An arrow kills by bleeding, so both lungs matter. Broadside or slightly quartering away is the shot to wait for. Use the pin for the distance."},
		{"id": "bow_toward", "at": "hill", "dist": 22, "turn": 40, "gun": "bow_compound", "why": "Quartering toward you, the shoulder covers most of the lungs, and an arrow may not get through it. With a bow, let this one go and wait for it to turn."},
		{"id": "bear", "at": "hill", "dist": 75, "turn": 90, "sp": "bear", "gun": "rifle3006", "shoot": true, "why": "Long hair makes a bear's body look deeper than it is. Aim close behind the front leg, a third of the way up."},
		{"id": "deer_steep", "at": "hill", "dist": 70, "turn": 172, "why": "Almost straight away from you: only a sliver of the lungs is open, behind the whole length of the gut. This is no shot. Wait."},
		{"id": "elk_away", "at": "hill", "dist": 110, "turn": -135, "sp": "elk", "gun": "rifle3006", "shoot": true, "why": "Quartering away: farther back than on a broadside elk, so that the bullet travels forward to the far shoulder."},
	],
}

## Each: the question, three answers (the first is the right one: they are shuffled when asked), and why.
const QUESTIONS := {
	"handling": [
		["Which guns do you treat as if they were loaded?", ["Every gun, every time", "Any gun you haven't checked today", "Guns with the safety off"], "Every gun, even one you unloaded a minute ago. It is the first rule, because people have been shot with guns that somebody was sure were empty."],
		["Where should the muzzle point while you walk?", ["In a safe direction, always", "Anywhere, as long as the safety is on", "At the ground right in front of your boots"], "A safe direction is one where nobody would be hurt if the gun went off. A safety is a mechanical part, and it can fail."],
		["When does your finger go on the trigger?", ["When the sights are on the target and you have decided to shoot", "As soon as you see an animal", "Whenever the gun is on your shoulder"], "Until then it rests outside the trigger guard. A stumble or a fright makes a hand close."],
		["Something brown moves in the brush. What do you look at it with?", ["Binoculars", "The scope on your rifle", "Nothing: if it is brown it is a deer"], "Looking through the scope means pointing a loaded rifle at something you haven't identified. It could be a person."],
		["You come to a fence, and your rifle is loaded. What now?", ["Unload it, put it through first, then cross", "Put the safety on and climb over with it", "Hand it to your friend, loaded"], "Unload before you cross a fence or a ditch, climb a tree, or go over slippery or steep ground. With a friend, one holds both unloaded guns while the other crosses."],
		["Three of you walk side by side. A deer runs across in front of your friend. What do you do?", ["Don't shoot: it has left your zone of fire", "Swing with it and shoot past your friend", "Shoot quickly before your friend does"], "Agree on each hunter's zone before you set off, and never swing your gun outside your own."],
		["You slip, and the end of the barrel goes into the mud. What now?", ["Unload, and check that the barrel is clear", "Fire a shot to blow it clean", "Wipe the outside and hunt on"], "Even a little mud or snow in the barrel can make it burst. Unload first, then look and clean."],
		["You pull the trigger and it only clicks. What now?", ["Keep it pointed somewhere safe, wait, then unload", "Open it at once and look inside", "Look down the barrel"], "The cartridge can still go off late. Keep the muzzle in a safe direction for at least half a minute, then unload."],
	],
	"after": [
		["The deer runs off at the shot. What do you do first?", ["Watch where it goes, remember where it stood, and wait", "Run after it before it gets away", "Shoot again in its direction"], "Pick a landmark where it stood and another where you last saw it. Chasing makes a wounded deer run farther."],
		["You think the hit was good, but you didn't see it fall. How long do you wait before you follow?", ["At least half an hour", "One minute", "Until tomorrow"], "Left alone it usually lies down close by. Half an hour is the usual advice for a good hit, and longer if you aren't sure of it."],
		["The blood is pink, with little bubbles. What did you hit?", ["The lungs", "The gut", "A leg"], "Air from the lungs makes it frothy. The deer is usually not far."],
		["The blood is dark, with green bits in it. What now?", ["Back out quietly and give it many hours", "Follow at once while the trail is fresh", "Give up: it will be fine"], "That is a gut shot. The deer will die, but slowly. The usual advice is to wait 6 to 12 hours. Push it, and it can go so far that you never find it."],
		["You can't find any more blood. What now?", ["Mark the last spot and search in growing circles from it", "Go home", "Walk quickly the way you think it went"], "Hang something bright at the last blood so that you can always come back to it. Look for hair, tracks and turned leaves too, and get help."],
		["You are almost sure you missed. What do you do?", ["Go and look carefully for blood and hair anyway", "Wait for the next deer", "Shoot at the same spot to check the sights"], "Some deer show nothing when they are hit. You owe every animal you shoot at a proper look."],
		["The deer lies still. How do you walk up to it?", ["From behind, and make sure its eye doesn't react before you touch it", "From the front, and take hold of the antlers", "Put your gun down and hurry over"], "A stunned deer can jump up and hurt you. Touch the eye with a long stick: if it doesn't blink, it is dead. Keep your gun pointed safely, and unload it before you start work."],
	],
	"stand": [
		["When do you clip your harness on?", ["Before you leave the ground, and until you are back on it", "Once you are sitting in the stand", "Only when it is windy"], "Many falls happen while climbing, or stepping on and off the platform. A lifeline from the ground to above the stand keeps you clipped the whole way."],
		["How does your gun get up to the stand?", ["Unloaded, on a haul line, after you have climbed", "Loaded, on your back", "Held in one hand while you climb"], "Climb with both hands free. Unload it first, tie it on so that the muzzle never points at you, and pull it up when you are clipped in at the top."],
		["What do you wear in a tree stand?", ["A full-body harness", "A belt around your waist", "Nothing, if the stand has a seat"], "A belt or chest strap can squeeze so hard in a fall that you can't breathe. A full-body harness spreads the load and holds you upright."],
		["How do you climb the steps?", ["With three points touching all the time", "As fast as you can", "With one hand, so the other can hold your gear"], "Two feet and a hand, or two hands and a foot. Then one slip isn't a fall."],
		["You have fallen, and you hang in your harness. What now?", ["Take the weight off your legs, and get help or climb back", "Hang still until somebody comes by", "Unclip and drop to the ground"], "Hanging still in a harness traps the blood in your legs, and that can kill you. Stand in the relief strap, keep your legs moving, and carry a phone or a whistle where you can reach it."],
		["What do you do with your stand before the season?", ["Check every strap, bolt and step, and replace what is worn", "Nothing, if it held last year", "Paint it"], "Sun, squirrels and a growing tree wear out straps, and many falls start with something that broke. Look up recalls for your model too."],
		["Which tree do you hang it on?", ["A live, straight tree of the size the maker says", "A dead one, because it has no leaves", "Any tree with a good view"], "Dead wood breaks and lets go of screws and straps, and a trunk that is too thick or too thin lets the stand slip."],
		["Who should know where your stand is?", ["Somebody at home, with the time you will be back", "Nobody: it is a good spot", "Only the friend who is hunting with you"], "If you fall and can't call, that person is your way out."],
	],
}
