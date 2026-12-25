class_name SimLetters
extends RefCounted
## Every mail, by what sets it off. {co} your company, {who} the other company, {n} an amount, {item} {what} {depth} details of what happened.
## A choice is [id, text, effect]. Effects: "cash" in minutes of your profit (shown on the button), "anger", "xp", "boost" [speed, seconds], "grudge" with the rival it is about,
## "truce" with them, "loan" dollars from the bank, "insure", "stock" {good: n}, "say" what the reply says.

const BOARD := "board"
const PAM := "assistant"
const RIVAL := "rival"
const BANK := "bank"
const LAND := "land"

const ALL := {
	# ---- things that happened
	"welcome": [{"from": BOARD, "subject": "Welcome, and please stop screaming", "text": "Congratulations on your appointment as CEO of {co}. Your predecessor left suddenly, in several directions. You have a budget, a lead pipe and our full confidence, which can be withdrawn by post.",
		"choices": [["thanks", "Thank the board", {"say": "Noted. Gratitude is not a deliverable."}], ["ask", "Ask what happened to the predecessor", {"xp": 5, "say": "Growth happened."}]]}],
	"pam": [{"from": PAM, "subject": "Hi, I'm Pam", "text": "I run your calendar, your mail and, on Thursdays, your alibi. There's a farm to build and a thing in the portal that hates us. I've put both down for this morning.",
		"choices": [["coffee", "Ask for coffee", {"boost": [1.03, 120], "say": "It's coffee-coloured. That's as far as I'll go in writing."}], ["work", "Get straight to work", {"xp": 6, "say": "I'll tell the others you're one of those."}]]}],
	"death": [
		{"from": PAM, "subject": "Your first death!", "text": "HR counts it as unpaid leave. Some of your cash is still lying where you fell. If you fall again before you fetch it, accounts will call it a donation.",
			"choices": [["cake", "Was there cake?", {"say": "There was. We didn't wait."}], ["form", "Fill in the form", {"xp": 8, "say": "Thank you. Cause of death: 'optimism'."}]]},
		{"from": BOARD, "subject": "Re: your recent death", "text": "We noticed you were dead for part of the working day. The board takes no view on this, except the view that it should not become a habit.", "choices": []},
		{"from": PAM, "subject": "Dead again", "text": "I've stopped sending flowers and set up a standing order. It works out cheaper per funeral.",
			"choices": [["keep", "Keep the standing order", {"cash": -0.05, "boost": [1.03, 120], "say": "The staff find the lilies calming."}], ["stop", "Cancel it", {"say": "Cancelled. The lilies died, so there's a theme."}]]},
		{"from": LAND, "subject": "you again", "text": "we tasted your blood. notes of coffee and leverage. come back soon.", "choices": []}],
	"blade_offer": [{"from": PAM, "subject": "Something for your sword arm", "text": "You have seen a siege through, so here is an extra. Open Settings, Game, and switch on \"Blade follows the mouse\". Then sweep, push, pull or circle the mouse as you attack, and the blow changes. Switch it off again if it gets in your way.",
		"choices": [["try", "I will try it", {"xp": 5, "say": "It is in Settings, Game. I can't press it for you."}], ["no", "Not for me", {"say": "Then nothing changes. I like that in a memo."}]]}],
	"goals_1": [{"from": BANK, "subject": "Final notice (first of several)", "text": "Your predecessor financed the lead pipe. Our Mr. Repo is waiting at the portal to discuss it. He has brought a chain. He is a very good listener once you stop moving.",
		"choices": [["fight", "I'll be right there", {"xp": 10, "say": "He looks forward to it. He has so little."}], ["who", "Offer to pay for the pipe", {"say": "The outstanding balance is personal."}]]}],
	"goals_2": [{"from": LAND, "subject": "he is stretching", "text": "you have dug enough. the warden has read your annual report. he did not like the appendix. come to the portal and he will explain it to you slowly.", "choices": []}],
	"goals_3": [{"from": BOARD, "subject": "The Foreman has concerns", "text": "Your site Foreman predates the site, the company and possibly the sky. He has concerns about your methods and a very large saw. We suggest you hear him out from behind something.", "choices": []}],
	"goals_4": [{"from": BOARD, "subject": "An invitation", "text": "The Chairman has cleared his afternoon. He has never cleared his afternoon. He asks that you come to the portal and bring your shares, your keys and your next of kin's bank details.",
		"choices": [["accept", "Accept", {"xp": 40, "say": "He has put you under 'Any other business'."}], ["agenda", "Ask for the agenda", {"say": "1. You.  2. Minutes of item 1."}]]}],
	"chapter_2": [{"from": BOARD, "subject": "Expansion", "text": "The Repo Man has been reclassified as a loss. You may now build an armory and go deeper into the Rift. Legal asks that you stop calling it 'the hole'.",
		"choices": [["bonus", "Give the staff a bonus", {"cash": -0.3, "boost": [1.06, 240], "say": "They have asked what they did. We don't know either."}], ["pizza", "Give the staff a pizza", {"boost": [1.02, 120], "say": "One pizza. For everyone. A classic."}]]}],
	"chapter_3": [{"from": BOARD, "subject": "Monopoly", "text": "With the Warden gone, regulators can find no one else to complain to. Shield domes and crystal reactors are now on the approved list. The list was approved by you.", "choices": []}],
	"chapter_4": [{"from": BOARD, "subject": "The view from up here", "text": "You may now build a trading tower. From the top floor you'll be able to see everything you own, and through a small window at the back, everything you've done.", "choices": []}],
	"won": [{"from": PAM, "subject": "You're the Chairman now", "text": "The Chairman's chair is yours. It's warm, which nobody can explain. I've ordered new business cards. They just say 'Yes?'.",
		"choices": [["sit", "Sit down", {"xp": 100, "say": "It suits you. That's the worrying part."}], ["raise", "Give Pam a raise", {"cash": -0.5, "boost": [1.08, 600], "say": "I've already given myself one. This makes two."}]]}],
	"boss_wake": [
		{"from": PAM, "subject": "Someone at the portal for you", "text": "{what} is here without an appointment. I offered the waiting area and it was destroyed.", "choices": []},
		{"from": PAM, "subject": "Re: loud noises", "text": "Facilities confirm the shaking is {what} and not the boiler. The boiler is a separate ticket.", "choices": []}],
	"boss_dead": [
		{"from": BOARD, "subject": "Well done, probably", "text": "We hear {what} is no longer with the organisation. Please make sure the exit interview is on file and the body isn't on the drive.",
			"choices": [["party", "Hold a party", {"cash": -0.2, "boost": [1.05, 240], "say": "Somebody made a speech. It was short, for a eulogy."}], ["memo", "Send a memo", {"xp": 15, "say": "'Regarding the corpse' has been read by everyone."}]]},
		{"from": LAND, "subject": "that one was our favourite", "text": "we liked {what}. we will make another. we have so much ground and so little to do.",
			"choices": [["sorry", "Say sorry", {"anger": -4, "say": "it sounded like you meant it. it will be remembered as a bad impression."}], ["invoice", "Send them the cleaning bill", {"cash": 0.15, "anger": 5, "say": "it was paid in teeth. finance took them."}]]}],
	"big_sale": [
		{"from": PAM, "subject": "That's a lot of money", "text": "We just took {n} in one go. Accounts rang the bell. It isn't a bell for good news, it's the fire bell, but nobody had the heart to say so.", "choices": []},
		{"from": BANK, "subject": "We've always liked you", "text": "We see that {n} has arrived. We would like to be closer friends. Attached is a photograph of our whole branch smiling.",
			"choices": [["fine", "Accept the gift basket", {"stock": {"bread": 6}, "say": "It's bread. It was somebody else's collateral."}], ["no", "Ignore it", {"say": "They've sent a second photograph. They're closer."}]]}],
	"raid_warn": [
		{"from": PAM, "subject": "Visitors", "text": "Some large men from {who} are on their way, and none of them signed in. I've put out biscuits and unscrewed the door handles.", "choices": []},
		{"from": RIVAL, "subject": "Courtesy notice", "text": "Our colleagues will visit your {what} shortly for an unannounced inspection. This is the announcement. We're not animals.", "choices": []}],
	"raid_held": [
		{"from": PAM, "subject": "Visitors have left", "text": "{who}'s people are gone. Two of them asked if we're hiring. I kept their CVs, which were mostly tattoos.",
			"choices": [["gloat", "Send {who} the bill", {"cash": 0.15, "grudge": 8, "say": "They paid it. In coins. One at a time."}], ["quiet", "Say nothing", {"grudge": -6, "say": "Dignified. They'll hate that in a quieter way."}]]},
		{"from": BOARD, "subject": "Re: the brawl in the car park", "text": "We understand {who} sent thugs and that you sent them back. Please record this under 'client relations'.", "choices": []}],
	"raid_lost": [
		{"from": RIVAL, "subject": "Nothing personal", "text": "Lovely {what} you had. If you'd like it to stop, we take cash. If you'd like it to continue, we also take cash, from your storage.",
			"choices": [["truce", "Offer a truce", {"cash": -0.6, "truce": true, "say": "Accepted. Our colleagues will be sad. They'd bought new shoes."}], ["war", "Promise revenge", {"grudge": 10, "xp": 15, "say": "We've framed your letter."}]]},
		{"from": PAM, "subject": "Inventory", "text": "I've counted what {who} took. It's easier to list what they left: the smell, mostly.", "choices": []}],
	"grudge_outgrown": [{"from": RIVAL, "subject": "Congratulations on your success", "text": "We saw your figures. We printed them out. We put them on the wall. We have since stopped using that room for anything else.",
		"choices": [["kind", "Send flowers", {"cash": -0.15, "grudge": -20, "say": "They have been tested for listening devices. Thank you."}], ["smug", "Send your figures again, larger", {"grudge": 15, "xp": 10, "say": "Received. Our colleagues will be in touch, probably with your knees."}]]}],
	"grudge_shares": [{"from": RIVAL, "subject": "Your sudden interest in us", "text": "We notice you've been buying our shares. Our founder sleeps with them under the pillow now, and with one eye on the window.",
		"choices": [["calm", "It's only an investment", {"grudge": -12, "say": "That's what the last owner said about the lake."}], ["more", "I like what I see", {"grudge": 12, "say": "We've changed the locks. And the founder."}]]}],
	"grudge_poach": [{"from": RIVAL, "subject": "Our contract", "text": "That was our customer. We had a relationship. We knew the names of his children, and he knew we knew.",
		"choices": [["sorry", "Apologise", {"grudge": -10, "say": "Accepted in part."}], ["market", "It's a free market", {"grudge": 8, "say": "It is. We're pricing some people right now."}]]}],
	"grudge_raid": [{"from": RIVAL, "subject": "WE SAW YOUR LOGO", "text": "Next time, tell your thugs to take off the company fleece. We're not angry. We're hiring.",
		"choices": [["deny", "Deny everything", {"grudge": -4, "say": "They were carrying your business cards."}], ["own", "Ask for feedback", {"grudge": 8, "xp": 10, "say": "Two stars. Would not be raided again."}]]}],
	"poached": [
		{"from": RIVAL, "subject": "Beat you to it", "text": "You were so close on that {what} contract. We lost money on it. We'd do it again. We've told the shareholders it was marketing.", "choices": []},
		{"from": PAM, "subject": "The {what} contract", "text": "{who} snatched it from under you. I've returned our half of the goods to storage and my half of the champagne to the cupboard.", "choices": []}],
	"truce_offer": [{"from": RIVAL, "subject": "A pause", "text": "Our thugs have asked for a long weekend. Shall we call it peace? We'd both save on dentistry.",
		"choices": [["yes", "Agree to a truce", {"truce": true, "say": "Splendid. We'll hate you in an advisory capacity."}], ["no", "No deal", {"grudge": 6, "say": "Then the weekend is cancelled. They cried."}]]}],
	"missed": [
		{"from": BANK, "subject": "A small matter of everything you own", "text": "You've missed a payment. We're not worried. We've started measuring your office for curtains, but that's a hobby.",
			"choices": [["beg", "Ask for patience", {"say": "We have plenty. It's charged by the minute."}], ["sell", "Sell the office plants", {"cash": 0.12, "say": "The ficus has been with us since the start. Goodbye, Gary."}]]},
		{"from": PAM, "subject": "The bank rang", "text": "I said you were in a meeting. They asked which one. I panicked and said 'the big one'. If we miss three payments they take land, so perhaps we should have one.", "choices": []}],
	"broke": [
		{"from": PAM, "subject": "We have no money", "text": "There are {n} in the till and one of them is a button. The bank's emergency desk may still lend a little. I've dressed the numbers in their best clothes.",
			"choices": [["jar", "Raid the swear jar", {"cash": 0.35, "say": "It was fuller than the till. I'd like to thank the drill crew."}], ["pay", "Pay the staff in exposure", {"boost": [0.98, 90], "say": "They've been exposed. Mostly to the weather."}]]},
		{"from": BOARD, "subject": "Liquidity", "text": "It's come to our notice that the company is out of cash. Traditionally, companies have some. Please look into it.", "choices": []}],
	"auction": [{"from": BANK, "subject": "Everything must go", "text": "A piece of your land is up for auction. There'll be light refreshments. If you'd like to bid on your own property you're very welcome, it's always moving.", "choices": []}],
	"ransacked": [{"from": PAM, "subject": "The office, in a manner of speaking", "text": "Headquarters was ransacked. I hid under the desk with the petty cash and a stapler, and I'd like it noted that only one of us was brave.",
		"choices": [["medal", "Give the stapler a medal", {"boost": [1.04, 180], "say": "Morale is up. The stapler has asked for an office."}], ["door", "Buy a better door", {"cash": -0.15, "anger": -2, "say": "It's steel. It says PULL. You have to push. They'll never work it out."}]]}],
	"wrecked": [
		{"from": PAM, "subject": "We're one {what} short", "text": "The creatures knocked down a {what}. I've updated the floor plan with a black pen. A tower would cost less than the pen budget at this rate.", "choices": []},
		{"from": LAND, "subject": "your {what} was in our way", "text": "it stood where a nice bit of mud used to be. it is mud again. you're welcome.", "choices": []}],
	"contract": [
		{"from": BOARD, "subject": "Client feedback", "text": "The customer calls the delivery 'complete' and your driver 'visibly haunted'. We consider this our best review.", "choices": []},
		{"from": PAM, "subject": "Contract done", "text": "They paid {n} and asked if we do weddings. I said we do most things to most people.",
			"choices": [["wed", "Do the wedding", {"cash": 0.12, "say": "The cake was fuel. They'd been warned."}], ["no", "We don't do weddings", {"xp": 6, "say": "They'll be very happy, or married, at least."}]]}],
	"takeover": [{"from": BOARD, "subject": "A new subsidiary", "text": "{who} is yours. Its staff have been told to be themselves, and then given a form that says who that is.",
		"choices": [["keep", "Keep the old logo", {"boost": [1.03, 240], "say": "They wept. In a branded way."}], ["burn", "Burn the old logo", {"cash": 0.2, "say": "It was made of quite valuable wood."}]]}],
	"owned": [{"from": RIVAL, "subject": "Welcome to the family", "text": "You belong to us now. Not in a sinister way. There's a mug. You may buy yourself free whenever you can afford it, which we will be watching with interest, at interest.", "choices": []}],
	"rift_first": [{"from": PAM, "subject": "You left your phone on the desk", "text": "I see you've walked into a hole in reality during office hours. Whatever you carry out is ours, whatever you drop in there is gone. Your base won't be touched while you're out. I've put a sign up.", "choices": []}],
	"rift_home": [
		{"from": PAM, "subject": "Expenses: 1 abyss", "text": "Goods marked at {n} came home with you from depth {depth}. Finance has filed them under 'found on floor'. The factory can turn voidglass into relicware, and the kitchen says it can cook with essence. It says a lot of things.", "choices": []},
		{"from": BOARD, "subject": "Re: the hole", "text": "Depth {depth} was profitable. Marketing would like to call it 'the Vertical'. Please don't encourage them.",
			"choices": [["ok", "Call it the Vertical", {"cash": 0.1, "say": "The brochure has a man in a suit falling. Sales are up."}], ["no", "It's a hole", {"xp": 10, "say": "Honest. It won't catch on."}]]}],
	"rift_death": [
		{"from": LAND, "subject": "thank you for the donation", "text": "two thirds of it. so generous. you were carried out by something we had to promise a favour.", "choices": []},
		{"from": PAM, "subject": "You were delivered", "text": "Something with too many elbows left you at the front desk and asked me to sign. It kept most of what you had. I didn't argue about the elbows.",
			"choices": [["rest", "Take the afternoon off", {"boost": [0.99, 60], "xp": 10, "say": "It's 5 p.m. You've taken a symbol off."}], ["again", "Go straight back in", {"xp": 6, "say": "I'll keep the form open."}]]}],
	"item": [
		{"from": PAM, "subject": "Insurance won't cover this", "text": "I've had a look at your {item}. It hummed at me. Then it asked for my reporting line. Please keep it off the good table.", "choices": []},
		{"from": BOARD, "subject": "Personal effects", "text": "We understand you've acquired a {item}. Company policy allows one weapon per executive. Company policy is also in the shredder, so.", "choices": []}],
	"truck_lost": [
		{"from": PAM, "subject": "A truck, formerly", "text": "One of our trucks has been eaten, more or less. The crate is still out there if you want to walk over to it. The driver walked back. He'd like to talk about the word 'routine'.",
			"choices": [["day", "Give the driver a day off", {"cash": -0.05, "boost": [1.03, 150], "say": "He spent it checking under his bed."}], ["horn", "Give the driver a louder horn", {"anger": 1, "xp": 5, "say": "Everybody knows where he is now. Everybody."}]]},
		{"from": LAND, "subject": "we caught one of the fast ones", "text": "it was crunchy, then it was rubber. the small man inside ran away. send a rounder one.", "choices": []}],
	"robots": [{"from": PAM, "subject": "The robots have started", "text": "They don't eat, sleep or join a union. One of them has already asked what I do here, and wrote down the answer.",
		"choices": [["friend", "Assure Pam she's safe", {"boost": [1.04, 180], "say": "I know. I've got its charger."}], ["silent", "Say nothing", {"say": "Noted. I've got its charger."}]]}],
	"reactor": [{"from": LAND, "subject": "what have you plugged in", "text": "we can hear it from under the mountain. it is singing. it is singing about us.",
		"choices": [["lead", "Line the walls with lead", {"cash": -0.25, "anger": -6, "say": "quieter. we can only hear it in our dreams now, and yours."}], ["louder", "Turn it up", {"anger": 4, "boost": [1.05, 180], "say": "oh. it does the high notes too."}]]}],
	"exchange": [{"from": BANK, "subject": "Your very tall building", "text": "We see your tower from our office. We've moved the desks to face away. Congratulations, sincerely, from the shade.", "choices": []}],
	"level_5": [{"from": PAM, "subject": "You're getting better at violence", "text": "The staff have noticed. They've started agreeing with you before you finish sentences. I've booked you a course called 'Presence', but I think you've passed.", "choices": []}],
	"level_15": [{"from": BOARD, "subject": "Appraisal", "text": "Strengths: strength. Areas for growth: warmth, listening, not standing in doorways holding that. Overall: please don't be upset with us.", "choices": []}],
	"worth_50": [{"from": BOARD, "subject": "Fifty thousand", "text": "{co} is worth $50,000. That's more than the village that used to be here, and the village had a mill.",
		"choices": [["mill", "Donate to the village", {"cash": -0.2, "anger": -8, "say": "There's no village. The money has been spent on a bench. It's a nice bench."}], ["next", "Aim for a hundred", {"xp": 20, "say": "That's the spirit. The other spirits are in the well."}]]}],
	"worth_100": [{"from": BANK, "subject": "Six figures", "text": "You're worth $100,000. Our manager would like to have lunch with you. Our manager doesn't usually have lunch. Our manager has people.",
		"choices": [["lunch", "Go to lunch", {"cash": 0.2, "say": "You were charming. He's asked for a lock of your hair, for the file."}], ["busy", "Too busy", {"xp": 20, "say": "He respects that. He's having your chair at lunch instead."}]]}],
	"worth_200": [{"from": BOARD, "subject": "A quiet word", "text": "You're worth $200,000, which is more than some of us. We're thrilled. We've also started locking our office doors, as a wellness initiative.", "choices": []}],

	# ---- whenever they fit
	"any": [
		{"id": "fridge", "from": PAM, "subject": "The fridge", "text": "Someone has labelled everything in the office fridge 'property of the land'. The handwriting is roots.",
			"choices": [["leave", "Leave the food alone", {"anger": -2, "say": "Good call. The yoghurt has moved anyway."}], ["eat", "Eat it", {"anger": 2, "boost": [1.03, 120], "say": "You ate the yoghurt. You can hear moss now."}]]},
		{"id": "team", "from": BOARD, "subject": "Team building", "text": "Studies show that teams who suffer together stay together. We've enclosed three studies and a rope.",
			"choices": [["rope", "Do the rope exercise", {"cash": -0.08, "boost": [1.04, 200], "say": "Trust is up. So is Kevin. He's still up there."}], ["no", "Everyone has work to do", {"say": "The rope is non-refundable."}]]},
		{"id": "slogan", "from": PAM, "subject": "Slogan contest", "text": "The finalists are 'We Dig You', 'Growth At Any Cost' and 'Please Help, They Won't Let Us Leave'. The last one polls well.",
			"choices": [["dig", "We Dig You", {"cash": 0.08, "say": "Printed on 400 mugs. The mugs are already sold."}], ["help", "Please Help", {"boost": [1.02, 180], "say": "Customers find it 'refreshingly direct'."}]]},
		{"id": "birthday", "from": PAM, "subject": "It's somebody's birthday", "text": "Nobody will say whose. There's a card going round. It's been signed by eleven people and one hoof.",
			"choices": [["sign", "Sign it", {"boost": [1.03, 120], "say": "You wrote 'Regards'. They were moved."}], ["cake", "Buy a cake", {"cash": -0.05, "boost": [1.05, 180], "say": "It was for the hoof. The hoof is delighted."}]]},
		{"id": "printer", "from": PAM, "subject": "The printer", "text": "It has printed the same page for an hour. The page says SOON. IT want to know if you'd like it in colour.",
			"choices": [["off", "Switch it off", {"anger": -1, "say": "It's off. It's still printing."}], ["colour", "Colour, please", {"cash": -0.03, "xp": 12, "say": "The colour is red. We're out of red."}]]},
		{"id": "consult", "from": BOARD, "subject": "A consultant has been engaged", "text": "He'll watch your staff for a while and then tell you what your staff already told you, with arrows.",
			"choices": [["let", "Let him in", {"cash": -0.15, "boost": [1.06, 240], "say": "His report says 'work faster'. There were arrows."}], ["lose", "Lose him in the Rift", {"anger": -3, "xp": 10, "say": "He sent an invoice from the other side."}]]},
		{"id": "lawsuit", "from": PAM, "subject": "We're being sued by a tree", "text": "It's a good lawyer, too. It's been standing there for four hundred years and saw everything.",
			"choices": [["settle", "Settle out of court", {"cash": -0.12, "anger": -5, "say": "The tree has accepted and dropped the charges, along with some leaves."}], ["fight", "See it in court", {"cash": 0.1, "anger": 4, "say": "You won. The courtroom was panelled with a relative."}]]},
		{"id": "intern", "from": PAM, "subject": "The new intern", "text": "She's keen, she's quick, and I'm fairly sure she's three crawlers in a blazer. Her spreadsheets are excellent.",
			"choices": [["hire", "Hire them properly", {"cash": -0.05, "boost": [1.05, 240], "say": "They've asked for one salary and three chairs."}], ["out", "Let them go", {"xp": 10, "say": "They went in three directions. They kept the blazer."}]]},
		{"id": "ethics", "from": BOARD, "subject": "Mandatory ethics training", "text": "The course takes four minutes. There used to be more in it.",
			"choices": [["take", "Take the course", {"xp": 12, "say": "Your certificate has been sold."}], ["skip", "Send someone else as you", {"boost": [1.02, 120], "say": "They passed. You're now officially better than you are."}]]},
		{"id": "chairs", "from": PAM, "subject": "Ergonomic chairs", "text": "The staff would like chairs. I explained that chairs are how it starts.",
			"choices": [["buy", "Buy the chairs", {"cash": -0.12, "boost": [1.05, 300], "say": "They're sitting. They look dangerously comfortable."}], ["stand", "Standing desks", {"say": "We removed the chairs and called it wellness."}]]},
		{"id": "podcast", "from": PAM, "subject": "They want you on a podcast", "text": "It's called 'Grindset Necromancy'. They've got eleven listeners, and nine of them are staff.",
			"choices": [["go", "Go on the podcast", {"cash": 0.06, "xp": 10, "say": "You said 'synergy' and a listener fainted."}], ["no", "Decline", {"say": "They ran an hour of silence and called it your episode. It's their best one."}]]},
		{"id": "ghost", "from": PAM, "subject": "Meeting room B", "text": "It's haunted by a middle manager. He isn't violent. He just keeps asking for updates.",
			"choices": [["update", "Give him an update", {"boost": [1.04, 200], "say": "He nodded, wrote it down and passed through the wall, satisfied."}], ["burn", "Seal the room", {"cash": -0.04, "xp": 12, "say": "He's scheduled a meeting about it. In your room."}]]},
		{"id": "survey", "from": BOARD, "subject": "Staff survey results", "text": "Happiness is at 12%. We asked what would help, and the answers have been destroyed for their safety.",
			"choices": [["fruit", "Free fruit", {"cash": -0.05, "boost": [1.03, 200], "say": "Happiness is at 13%. Someone cried into a pear."}], ["recount", "Recount", {"say": "Happiness is at 91%. The new method is quicker too."}]]},
		{"id": "loanad", "from": BANK, "subject": "You've been pre-approved", "text": "For what, we can't say until you've signed. But it's $1,000, today, and our regards.",
			"choices": [["take", "Take the $1,000 loan", {"loan": 1000, "say": "Done. The regards are accruing."}], ["no", "No thank you", {"say": "People who say no often say please later."}]]},
		{"id": "fees", "from": BANK, "subject": "Fee update", "text": "We've introduced a fee for reading about fees. This one is on us, as you're new, or old, or valued.", "choices": []},
		{"id": "vault", "from": BANK, "subject": "Something in your deposit box is knocking", "text": "It's polite, and it keeps office hours. But the other boxes have started knocking back.",
			"choices": [["open", "Open it", {"cash": 0.1, "anger": 1, "say": "It was money. It wanted to be with its own kind."}], ["leave", "Leave it in there", {"xp": 10, "say": "It's stopped. We can hear it listening."}]]},
		{"id": "moss", "from": LAND, "subject": "small request", "text": "stop putting posts in us. we would like one afternoon without posts.",
			"choices": [["ok", "Observe a post-free afternoon", {"boost": [0.96, 120], "anger": -8, "say": "it was a good afternoon. we grew a flower. you may look at it once."}], ["no", "Business is business", {"anger": 3, "say": "then teeth are teeth."}]]},
		{"id": "seed", "from": LAND, "subject": "a present", "text": "we left something on your step. it is not a trap. we do not have a word for trap. we do have a word for step.",
			"choices": [["take", "Take it in", {"stock": {"emberroot": 12}, "say": "emberroot. still warm. don't ask what it was warm from."}], ["bin", "Leave it outside", {"anger": -1, "say": "it has grown a second step."}]]},
		{"id": "river", "from": LAND, "subject": "about the river", "text": "it used to go the other way. it liked it. did you do that, or was it the other ones in ties?",
			"choices": [["fix", "Pay to turn it back", {"cash": -0.2, "anger": -9, "say": "it says thank you. it says it in your cellar."}], ["blame", "It was the other ones", {"anger": -1, "say": "we thought so. they had that sort of tie."}]]},
		{"id": "dream", "from": LAND, "subject": "we were in your dream", "text": "you were late for a meeting and had no teeth. we were the meeting. we also had your teeth.", "choices": []},
		{"id": "alarm", "from": PAM, "subject": "Fire drill", "text": "We held a fire drill. Everyone went to the assembly point. The assembly point went somewhere else.",
			"choices": [["again", "Hold it again", {"boost": [0.98, 60], "xp": 14, "say": "Better. We only lost the clipboard."}], ["fine", "Good enough", {"say": "I've marked it 'mostly evacuated'."}]]},
		{"id": "merger", "from": BOARD, "subject": "Have you tried synergy", "text": "One of our members read about synergy on a plane and won't rest. Please do some, visibly, near a window.",
			"choices": [["window", "Do some synergy", {"boost": [1.03, 150], "say": "He saw it. He's resting now."}], ["real", "Send him the real figures", {"xp": 10, "say": "He asked which way up they go."}]]},
	],
	# ---- when something looks wrong
	"no_tower": [{"from": PAM, "subject": "Security", "text": "Our security consists of a sign saying BEWARE OF THE DOG. There's no dog. The creatures can't read, so we've failed on two levels. A defense tower does both.", "choices": []}],
	"anger_high": [
		{"from": LAND, "subject": "we are not angry", "text": "we are disappointed. no. we checked. we are angry.",
			"choices": [["plant", "Plant some trees", {"cash": -0.3, "anger": -12, "say": "they are small. so were you, once. we will wait and see."}], ["pr", "Issue a statement", {"cash": -0.05, "anger": -2, "say": "'We hear you.' you didn't. but it was nicely printed."}]]},
		{"from": PAM, "subject": "The ground is growling", "text": "Only during meetings, so opinion is divided. If it gets to 100 something wakes up at the portal, and I'll be working from home.", "choices": []}],
	"full": [{"from": PAM, "subject": "The storage is full", "text": "We've run out of shelves. I've put the rest in your office. If you need your desk, it's under the {what}. A warehouse, a truckload of sales or a very large match would solve it.", "choices": []}],
	"no_power": [{"from": PAM, "subject": "The lights", "text": "We're using {n} percent more power than we make, so everything runs slowly, including me. This mail took an hour. Could we have a generator?", "choices": []}],
	"rich": [{"from": BOARD, "subject": "Your very large pile of money", "text": "There's {n} in the till doing nothing. We've sent it a motivational poster. Failing that, please spend it on something that grows.", "choices": []}],
	"debt": [{"from": BANK, "subject": "Thinking of you", "text": "You owe us {n}. We don't mention it to worry you. We mention it because we've had it put on a cake.",
		"choices": [["eat", "Eat the cake", {"stock": {"bread": 4}, "say": "Interest was in the filling."}], ["pay", "Send flowers", {"cash": -0.03, "xp": 6, "say": "They've been valued and added to your assets, then deducted."}]]}],
	"far": [{"from": PAM, "subject": "Crates in the wild", "text": "Some of our buildings are too far from storage, so the trucks fetch what they make. If crates pile up, another truck or a warehouse close by would help. So would the drivers looking less like snacks.", "choices": []}],
	"insurance": [{"from": BANK, "subject": "Have you considered disaster", "text": "Disaster has considered you. For a small sum every minute we'll pay back most of any building you lose. We offer this to everyone we expect to hear from.",
		"choices": [["yes", "Insure us", {"insure": true, "say": "Covered. Now nothing will happen, and you'll resent it."}], ["no", "We'll risk it", {"say": "Lovely. We've put you on the calendar."}]]}]
}


static func count() -> int:
	var n := 0
	for k: String in ALL:
		n += ALL[k].size()
	return n
