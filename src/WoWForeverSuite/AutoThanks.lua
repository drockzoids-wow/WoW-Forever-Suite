local _, Suite = ...
local Thanks = {}
Suite.AutoThanks = Thanks
table.insert(Suite.modules, Thanks)

-- Keep one copy of each line. Shuffle in place and avoid a repeat across refills.
local general = {
    "Thanks! I feel a little better prepared for whatever's next.",
    "Just when I needed a boost! Thanks!",
    "Oh hey, I feel tougher already. Thanks!",
    "Thanks! Now I can afford to be a little more adventurous.",
    "You just made my day a little easier. Thanks!",
    "My next quest just got easier. Thanks!",
    "Thanks! You've put a little spring in my step.",
    "That was a nice surprise. I needed that extra edge! Cheers!",
    "Thanks! My next bad decision just got a little safer.",
    "You just improved my odds. I owe you a drink!",
    "Thanks! I'm feeling a little more heroic already.",
    "Look at me, all fancy now! Thanks!",
    "My buff bar just got a little prettier. Cheers!",
    "Thanks! Now I'm ready to go help someone else!",
    "You just turned my 'maybe' into a 'let's try it'. Thanks!",
    "Thanks! The hard quests look a little less intimidating now.",
    "Thanks! Now I've got an excuse to do one more quest.",
    "You just tipped the odds in my favor. Thanks!",
    "Thanks! That beats anything I had in my bags.",
    "Thanks for stopping! That was just the boost I needed.",
    "Thanks! I'm ready for another round now.",
    "Thanks! I was a little short on confidence until just now.",
    "A little magic and I'm back in business. Thanks!",
    "Thanks! You just made my next adventure a little easier.",
    "Feeling much better about my next pull now. Thanks!",
    "Much obliged! The hunt just got a little easier.",
    "Thanks! I almost feel like I know what I'm doing now.",
    "I was one buff short of feeling brave. Thanks!",
    "A wild hero appeared and made me a little more heroic. Thanks!",
    "Cheers! My odds just went from dicey to decent.",
    "Thanks! You've given me the confidence to pull one more.",
    "You just saved me a little trouble. Thanks!",
}
local themed = {
    fortitude = {
        "Wow! I can live forever now!",
        "Thanks! I didn't know my health bar went that far!",
        "I might actually survive my next bad idea now. Thanks!",
        "You just saved me a trip to the spirit healer. Cheers!",
        "Thanks! I just went up a size in health bars!",
        "I feel ten feet tall all of a sudden! Thanks!",
        "Thanks! Now I can take an extra hit and still look brave.",
        "My health bar just outgrew its pants. Thanks!",
        "Thanks! Now I've got a little more room for mistakes.",
        "Thanks to you, my ghost finally gets a day off!",
    },
    intellect = {
        "I can finally read the quest text! Thanks!",
        "Thanks! Now I can count past ten with my boots on!",
        "I just had a thought! That's new. Thanks!",
        "Thanks! I just remembered what I opened my bags for!",
        "I could feel my brain level up just then. Thanks!",
        "Thanks! I finally understand my own talent choices.",
        "I just figured out how to fold a map. Thanks!",
        "Thanks! I can finally do auction house math in my head.",
        "Thanks! Now I can spell Stranglethorn without looking!",
        "Thanks! I just remembered where I put my hearthstone.",
    },
    mark = {
        "I feel right at home in the wild now! Thanks!",
        "Thanks! I just got a little better at everything!",
        "Thanks! I feel a little closer to nature already.",
        "My whole character sheet just perked up! Thanks!",
        "Thanks! I might finally pass for a friend of the squirrels.",
        "I can almost understand the trees now. Thanks!",
        "Thanks! I feel a little wilder already.",
        "Even my least favorite stat just got a raise. Thanks!",
        "Thanks! Suddenly I smell like pine needles and good decisions.",
        "I was hoping for one extra stat. You brought the whole forest! Thanks!",
    },
    thorns = {
        "Thanks! I can finally give hugs that come with a warning!",
        "Now I hit back without lifting a finger! Thanks!",
        "Thanks! The next thing that bites me is in for a surprise.",
        "Thanks! Now I can pop balloons just by walking past them!",
        "My armor just grew teeth. Thanks!",
        "Thanks! I finally have a defense against surprise hugs.",
        "You just turned me into a walking briar patch. Cheers!",
        "Thanks! Now I can win a staring contest with a cactus.",
        "Thanks! Now I can win a fight by standing here looking delicious.",
        "I just got promoted to porcupine. Cheers!",
    },
    spirit = {
        "Thanks! My get-up-and-go just got back!",
        "Thanks! My spirits just went up in more ways than one!",
        "I feel refreshed and I haven't even sat down yet. Thanks!",
        "Thanks! My sit-down breaks just got shorter.",
        "At this rate I'll be ready for the next pull before I finish typing. Thanks!",
        "Thanks! I can save a little on snacks now.",
        "My soul just took a very satisfying stretch. Thanks!",
        "Thanks! Even my ghost has a little more bounce now.",
        "Even standing still feels productive now. Cheers!",
        "Thanks! A quick breather goes a little further now.",
    },
    ward = {
        "Thanks! I just forgot what I was afraid of!",
        "I can finally check my mail without fearing another bill. Thanks!",
        "Thanks! Now I get to choose which way I run!",
        "Thanks! For once I'll be the one standing still when everyone bolts.",
        "I might actually be able to handle spiders now. Thanks!",
        "Thanks! My knees just stopped doing percussion.",
        "I feel exactly one dragon roar braver. Thanks!",
        "Thanks! I can finally open my repair bill.",
        "Thanks! My feet are finally taking orders from me.",
        "Thanks! Now I can save the screaming for the second roar.",
    },
    shadow = {
        "The shadows look a little less scary now. Thanks!",
        "Thanks! Now I feel a little better about dueling a warlock.",
        "Thanks! My own shadow just backed up a step.",
        "I feel ready for a staring contest with a voidwalker now. Thanks!",
        "Thanks! The dark will have to try a little harder now.",
        "Thanks! Warlocks just got a little less intimidating.",
        "Thanks! I can finally sleep with the lantern off.",
        "Thanks! Now I've got shade against the shade.",
        "I only packed sunscreen. Thanks for covering the night shift!",
        "Thanks! That next shadow bolt has an extra layer to get through now.",
    },
    might = {
        "Thanks! Now I can put a little more muscle behind a swing!",
        "I can open my own pickle jars now. Thanks!",
        "Thanks! Suddenly my weapon feels like a breadstick.",
        "I flexed and my bracers popped off. That's new! Thanks!",
        "Thanks! I might finally win an arm wrestle with an ogre.",
        "My swing just got a bit more ambitious. Cheers!",
        "Thanks! Now I can open doors marked pull by pushing.",
        "I think I could carry my own mount now. Thanks!",
        "Thanks! I can finally squeeze the last drop out of a potion.",
        "Now I can carry everything from the bank in one trip. Thanks!",
    },
    wisdom = {
        "Thanks! My blue bar just got a refill plan.",
        "I can finally stop drinking every twelve feet. Thanks!",
        "Thanks! I can walk right past the water vendor now.",
        "My mana comes with free refills now. Cheers!",
        "Thanks! Now I can spend my water money on cake.",
        "I just earned mana while typing this. Thank you!",
        "Thanks! My water supply might actually last me now.",
        "My blue bar just started paying interest. Thanks!",
        "Thanks! You've saved me from asking a mage for a keg.",
        "I can put the cork back in my mana potion now. Thanks!",
    },
    kings = {
        "Thanks! I guess I need a crown to go with these stats now!",
        "Now that I'm royalty, I decree shorter hearthstone cooldowns! Thanks!",
        "Thanks! Now I can declare my birthday a national holiday.",
        "Thanks! Do I have to wave with just my wrist now?",
        "I finally have the stats to match my royal ambitions. Thanks!",
        "Now I can dub thee Knight of the Roadside Buff. Cheers!",
        "Thanks! My stats just joined the nobility.",
        "Thanks! I suddenly feel qualified to run a small kingdom.",
        "Thanks! Now I can insist on a throne instead of a stool.",
        "Suddenly I'm royalty on an adventurer's budget. Many thanks!",
    },
    sanctuary = {
        "Thanks! I just got a little harder to dent.",
        "A little less ouch per punch now. Thanks!",
        "Thanks! You've turned me into a very small fortress.",
        "I can take a few more lumps now. Cheers!",
        "Thanks! My next trip to the blacksmith just got cheaper.",
        "Thanks! Now I've got a little more cushion for the next hit.",
        "Thanks! Now I can wade a little deeper into the murlocs.",
        "I feel like you just wrapped me in a cathedral. Thanks!",
        "Thanks! My next bruise just got downgraded.",
        "The wolves will have to chew a little longer now. Cheers!",
    },
    light = {
        "Thanks! A little holy patchwork goes a lot further now.",
        "The next paladin who heals me is going to feel extra talented now. Thanks!",
        "Thanks! My scrapes just qualified for the deluxe cure.",
        "I've just been pre-approved for extra healing. Cheers!",
        "Thanks! My dents are easier for a paladin to buff out now.",
        "Thanks! Now even a quick flash of healing goes further.",
        "My next holy heal just got a little extra gravy. Thanks!",
        "Thanks! I feel like a magnet for paladin heals now.",
        "Thanks! My health bar just put out a welcome mat for the Light.",
        "You've turned me into a better patient for the next paladin. Thanks!",
    },
    salvation = {
        "Thanks! Now I can let someone else have the spotlight.",
        "I just got a little harder to notice. Thanks!",
        "Thanks! My name looks much better down here on the threat meter.",
        "I can finally sneeze without pulling aggro. Cheers!",
        "Thanks! Now I can skip my turn as the punching bag.",
        "My attacks just learned to use their indoor voices. Thanks!",
        "Thanks! I just got moved to the back of the hate queue.",
        "I feel much less punchable now. Thank you!",
        "Thanks! I'll be a little less popular with angry monsters now.",
        "Thanks! Now my next crit can be our little secret.",
    },
    dampen = {
        "Thanks! You just turned the volume down on that fireball.",
        "A little less zap in my day now. Cheers!",
        "Thanks! Incoming lightning should only tickle now.",
        "My eyebrows might actually survive the next mage now. Thanks!",
        "Thanks! I can order my fireballs lukewarm now.",
        "Even the sparks sound quieter already. Thank you!",
        "Thanks! Now I've got a raincoat for the next spell shower.",
        "You just switched me to decaf magic. Cheers!",
        "Thanks! My hair might finally lie flat after a lightning bolt.",
        "Thanks! Incoming spells just lost a little of their kick.",
    },
    amplify = {
        "Thanks! You just turned the magic up to eleven!",
        "My next heal is going to need a bigger bottle now. Cheers!",
        "Thanks! Now I can get more out of a heal and a lot more out of a mistake.",
        "I ordered a small heal and you upgraded me to a large. Thanks!",
        "Thanks! My next heal just got as spicy as the fireballs.",
        "Thanks! Now I can make my healer look good.",
        "Thanks! Magic just got a lot louder around here.",
        "I think I can hear the heals coming now. Cheers!",
        "Thanks! A little healing goes a long way now. So does lightning.",
        "My next heal comes with a cherry on top now. Thanks!",
    },
}
-- Class is the recipient's. No target, pet, equipment or location queries.
local classLines = {
    HUNTER = {
        fortitude = { "Thanks! I might outlive my pet's patience now.",
            "My pet usually gets the big health bar. My turn! Thanks!" },
        intellect = { "Thanks! Now I can teach my pet tricks instead of the other way around.",
            "I finally figured out who's training whom. It's my pet. Thanks!" },
        mark = { "Thanks! My pet might finally accept me as one of the pack.",
            "Now I smell a little less like a hunter and a little more like the woods. Thanks!" },
        thorns = { "Thanks! Now anything that gets past my pet gets a mouthful of spikes.",
            "Now I can bite back without borrowing my pet's teeth. Thanks!" },
        spirit = { "Thanks! Now I can catch my breath before my pet gets bored.",
            "Shorter breaks for me mean more time for pet treats. Thanks!" },
        ward = { "Thanks! My pet won't have to fetch me after the next roar.",
            "Now I can face a growl without hiding behind my pet. Thanks!" },
        shadow = { "Thanks! I can worry less about shadow bolts and more about pet food.",
            "Now the dark has to get past more than my tracking skills. Thanks!" },
        might = { "Thanks! I might finally win a tug-of-war with my pet.",
            "Now I can carry the whole sack of pet food in one hand. Thanks!" },
        wisdom = { "Thanks! More mana for shots, more bag space for pet snacks.",
            "Now I can spend less time drinking and more time training my pet. Thanks!" },
        kings = { "Thanks! As my first royal act, I appoint my pet Minister of Snacks.",
            "Now I can officially knight my pet. Thanks!" },
        sanctuary = { "Thanks! Now I can take a few hits while my pet gets into position.",
            "I finally have a little extra hide of my own. Thanks!" },
        light = { "Thanks! Now a paladin can patch me up almost as fast as I mend my pet.",
            "Extra healing for me? My pet usually gets all the pampering. Thanks!" },
        salvation = { "Thanks! Now my pet has a better shot at keeping their attention.",
            "I can shoot a little louder and still let my pet take the credit. Thanks!" },
        dampen = { "Thanks! Less magic damage means fewer singed eyebrows to explain to my pet.",
            "Now I can track spellcasters with a little less dread. Thanks!" },
        amplify = { "Thanks! Bigger heals for me, and a good reason to keep my distance.",
            "Now I have twice the incentive to trap a caster before it casts. Thanks!" },
    },
    WARLOCK = {
        fortitude = { "Thanks! More health for me means more mana in disguise.",
            "Now I can trade a little more health for mana before my imp starts laughing. Thanks!" },
        intellect = { "Thanks! Now I can read the fine print in my demon contracts.",
            "I finally figured out the loophole my imp keeps using. Thanks!" },
        mark = { "Thanks! I can dabble in nature without telling my demons.",
            "A little more of everything and I didn't even have to sign in blood. Thanks!" },
        thorns = { "Thanks! Now my robes can be just as prickly as my imp.",
            "Now my enemies can hurt themselves while I pick a curse. Thanks!" },
        spirit = { "Thanks! I can get a little health back between questionable bargains.",
            "Now I can recover while my imp does all the talking. Thanks!" },
        ward = { "Thanks! Now I get to be the one doing the scaring.",
            "I can finally tell my demons who's boss without my voice cracking. Thanks!" },
        shadow = { "Thanks! Now I can handle a little more of my own medicine.",
            "A little insurance against rival warlocks! My demons approve. Thanks!" },
        might = { "Thanks! I might actually win an arm wrestle with my imp now.",
            "Now I can lug around even more soul shards. Thanks!" },
        wisdom = { "Thanks! A little mana I don't have to pay for in blood!",
            "My health bar just got a break from funding my spells. Thanks!" },
        kings = { "Thanks! My imp is officially the court jester now.",
            "Now I can demand royal treatment from my demons. Wish me luck! Thanks!" },
        sanctuary = { "Thanks! My robes just got a little closer to voidwalker hide.",
            "Now my demons can take a short break from taking hits for me. Thanks!" },
        light = { "Thanks! Now a paladin can refill my favorite source of mana even faster.",
            "Holy healing works better on me now? Let's keep that from my demons. Thanks!" },
        salvation = { "Thanks! My demons can finally take some of the blame for my curses.",
            "Now I can be a little more evil and a little less obvious. Thanks!" },
        dampen = { "Thanks! My robes just got a little more fireproof. My imp will be thrilled.",
            "Now a rival caster has to work a little harder to ruin my summoning. Thanks!" },
        amplify = { "Thanks! Bigger heals mean more health to turn into mana.",
            "Extra magic coming my way? I'll take the heals and let my demon handle the rest. Thanks!" },
    },
    WARRIOR = {
        fortitude = { "Thanks! Now my health bar can take as much punishment as my armor.",
            "More health? Now I can afford to lead with my face. Thanks!" },
        intellect = { "Thanks! Now I can read the instructions on my whetstone.",
            "I've finally figured out why my helmet has eye holes. Thanks!" },
        mark = { "Thanks! Every stat went up and I didn't have to replace a single piece of armor.",
            "Now I've got a little extra muscle under all this metal. Thanks!" },
        thorns = { "Thanks! Now even my armor gets a turn to swing.",
            "My armor just became a weapon. Best upgrade yet! Thanks!" },
        spirit = { "Thanks! Now I can catch my breath before I finish polishing my weapon.",
            "I can get back to swinging sooner now. My arms thank you!" },
        ward = { "Thanks! Now I can stand my ground without my greaves rattling.",
            "Finally, a way to keep my boots charging in the right direction. Thanks!" },
        shadow = { "Thanks! Something to cover the gaps in my armor against shadow bolts!",
            "Now I've got a little extra protection where steel comes up short. Thanks!" },
        might = { "Thanks! My weapon just got a lot easier to swing.",
            "Now I can hit hard enough to make my gauntlets jealous. Thanks!" },
        wisdom = { "Thanks! Now I know why my rage bar never turns blue.",
            "I've finally got the wisdom to let my weapon do the talking. Thanks!" },
        kings = { "Thanks! My helmet just got promoted to a crown.",
            "Now I can call these dents in my armor royal battle scars. Thanks!" },
        sanctuary = { "Thanks! A little extra padding under the armor goes a long way.",
            "Now I can take a hit without collecting quite so many dents. Thanks!" },
        light = { "Thanks! Now a paladin can patch me up faster than I can dent my armor.",
            "Extra holy healing? I can swing first and worry about bruises later. Thanks!" },
        salvation = { "Thanks! Now I can swing a little harder without demanding all the attention.",
            "You just made a warrior in noisy armor a little less noticeable. Impressive!" },
        dampen = { "Thanks! Now my armor won't heat up quite so fast under a fireball.",
            "A little spell padding for my armor! Just what I needed. Thanks!" },
        amplify = { "Thanks! Bigger heals mean I can get back to swinging sooner.",
            "Now I know which spells to catch with my armor. The green ones! Thanks!" },
    },
    MAGE = {
        fortitude = { "Thanks! My robes just got an extra health bar's worth of confidence.",
            "Now I can survive a little longer than my ice cubes. Thanks!" },
        intellect = { "Thanks! Now I can finally do portal math in my head.",
            "I just understood my own spellbook footnotes. Thanks!" },
        mark = { "Thanks! It's like enchanting every piece of my gear at once.",
            "Now I have a little nature magic to go with the fire and ice. Thanks!" },
        thorns = { "Thanks! Now my robes can fight back if anything gets too close.",
            "Finally, a little payback for anyone who interrupts my casting. Thanks!" },
        spirit = { "Thanks! Now I can recover while I conjure refreshments.",
            "Shorter mana breaks mean more time for portal orders. Thanks!" },
        ward = { "Thanks! Now I might finish a cast without running off halfway through.",
            "I finally have the nerve to open my reagent bill. Thanks!" },
        shadow = { "Thanks! One less school of magic to worry about dueling.",
            "Now my robes have a little insurance against warlocks. Thanks!" },
        might = { "Thanks! Now I can carry all the water everyone keeps asking for.",
            "I might actually leave a dent with a melee swing now. Thanks!" },
        wisdom = { "Thanks! At this rate I can drink less of my own merchandise.",
            "My mana just started conjuring itself. Thanks!" },
        kings = { "Thanks! I hereby declare conjured cake the royal dessert.",
            "Finally, a crown to go with my dress robes. Thanks!" },
        sanctuary = { "Thanks! My robes feel almost as sturdy as a proper ice barrier now.",
            "I just got a little more time to turn my attacker into a sheep. Thanks!" },
        light = { "Thanks! Now a paladin can fix my scrapes faster than I can conjure lunch.",
            "My robes are still flimsy, but holy healing goes further now. Thanks!" },
        salvation = { "Thanks! My fireballs just got a little more discreet.",
            "I can finally cast something louder than a whisper without feeling guilty. Thanks!" },
        dampen = { "Thanks! A little extra protection from the other end of a mage duel.",
            "Now I can take a little more of what I dish out. Thanks!" },
        amplify = { "Thanks! Now I can appreciate a big spell from the receiving end. Preferably a heal!",
            "You've made dodging incoming fireballs an even better idea. Thanks!" },
    },
    PRIEST = {
        fortitude = { "Thanks! Now I can spend a little longer healing everyone else first.",
            "My health bar finally got some attention too. Thanks!" },
        intellect = { "Thanks! I finally understand my own handwriting in the prayer book.",
            "Now I can do healing math without counting on my fingers. Thanks!" },
        mark = { "Thanks! A little nature magic goes nicely with my prayers.",
            "All those extra stats and I didn't even have to kneel. Thanks!" },
        thorns = { "Thanks! Now my robes can deliver a little divine justice too.",
            "Finally, a polite way to discourage interruptions during prayer. Thanks!" },
        spirit = { "Thanks! My prayers just got a little more staying power.",
            "Now I can recover between sermons a little faster. Thanks!" },
        ward = { "Thanks! I can finally look at everyone's health bars at once.",
            "Now I've got a little extra faith in my feet staying put. Thanks!" },
        shadow = { "Thanks! My prayers just got some backup against the dark.",
            "Now I've got a little more protection when the shadows answer back. Thanks!" },
        might = { "Thanks! Now I can lift the big hymnbook with one hand.",
            "My sermons just got a little more persuasive. Thanks!" },
        wisdom = { "Thanks! More mana for miracles, less time on drink breaks.",
            "Now I can afford an extra prayer or two. Thanks!" },
        kings = { "Thanks! Now I get to wear the crown instead of blessing it.",
            "I can finally declare a royal day of rest for healers. Thanks!" },
        sanctuary = { "Thanks! My robes finally have a little padding under the prayers.",
            "Now I can take a few more hits before I have to heal myself. Thanks!" },
        light = { "Thanks! Now I get a little extra when a paladin returns the healing favor.",
            "You've made it even nicer to be on the receiving end of a holy heal. Thanks!" },
        salvation = { "Thanks! My heals just got a little less interesting to angry monsters.",
            "Now I can pray a little louder without drawing a crowd. Thanks!" },
        dampen = { "Thanks! My vestments just got a little better at turning away spells.",
            "Now an enemy caster will have to work harder to interrupt my prayers. Thanks!" },
        amplify = { "Thanks! My own heals go a little further on me now.",
            "Now I can give myself the deluxe version of a quick heal. Thanks!" },
    },
    ROGUE = {
        fortitude = { "Thanks! More room for error when stealth fails me.",
            "Now I can take a few extra hits if somebody spots me. Thanks!" },
        intellect = { "Thanks! I finally figured out which end of the lockpick goes in first.",
            "Now I can count my winnings without taking off my boots. Thanks!" },
        mark = { "Thanks! Every stat went up and I swear I didn't pick a single pocket.",
            "Now I can blend into the bushes a little more convincingly. Thanks!" },
        thorns = { "Thanks! Now I can stab back without even drawing a blade.",
            "Finally, a reason to let someone else get the first poke. Thanks!" },
        spirit = { "Thanks! Now I can catch my breath between sneaky schemes.",
            "I can recover a little faster while I plan my next heist. Thanks!" },
        ward = { "Thanks! I finally have the nerve to check my own pockets.",
            "Now I can sneak away on purpose instead of sprinting off in terror. Thanks!" },
        shadow = { "Thanks! The shadows just got a little safer to hide in.",
            "Now I can spend even more time on the dark side. Thanks!" },
        might = { "Thanks! My backstabs just got a little more personal.",
            "Now I can pick heavier pockets. Thanks!" },
        wisdom = { "Thanks! I finally know why none of those blue potions give me energy.",
            "Now I've got the wisdom to check for traps before opening things. Thanks!" },
        kings = { "Thanks! I can finally pardon myself.",
            "Now I can call it collecting taxes instead of picking pockets. Thanks!" },
        sanctuary = { "Thanks! I just got a little more protection for when subtlety fails.",
            "Now my leathers can take another knock or two. Thanks!" },
        light = { "Thanks! Now a paladin can patch me up with fewer awkward questions.",
            "Extra holy healing for a rogue? Maybe there's hope for me yet. Thanks!" },
        salvation = { "Thanks! Now even my loudest stab is a little sneakier.",
            "You just made me harder to blame. A rogue's dream! Thanks!" },
        dampen = { "Thanks! A little less fire damage to my carefully cultivated air of mystery.",
            "Now I can sneak past spellcasters with a little more confidence. Thanks!" },
        amplify = { "Thanks! Bigger heals for when I fail to dodge the bigger spells.",
            "Now I have an even better reason to interrupt a cast. Thanks!" },
    },
    DRUID = {
        fortitude = { "Thanks! Now there's a little more bear in all my forms.",
            "That's a lot of extra health to squeeze into cat form. Thanks!" },
        intellect = { "Thanks! I finally understand what the squirrels have been telling me.",
            "Now I can count all my toes even when they're paws. Thanks!" },
        mark = { "Thanks! I'm feeling extra druid today.",
            "You just put a little more wild in every one of my forms. Thanks!" },
        thorns = { "Thanks! My fur just got a lot less pettable.",
            "Now I can scratch back even without claws. Thanks!" },
        spirit = { "Thanks! I can get back to shapeshifting a little sooner.",
            "Now I can recharge while I decide how many legs I want. Thanks!" },
        ward = { "Thanks! I'm a little less scaredy-cat now.",
            "Now I can choose when to turn tail. Thanks!" },
        shadow = { "Thanks! A little extra protection for the night shift in cat form.",
            "Now my fur can keep out a little more than the cold. Thanks!" },
        might = { "Thanks! My paws just got a little heavier.",
            "Now I can put some real muscle behind a bear hug. Thanks!" },
        wisdom = { "Thanks! A little more mana for changing my mind about forms.",
            "Now I can afford to be indecisive about paws or boots. Thanks!" },
        kings = { "Thanks! I can finally call myself king of the beasts.",
            "Now I get to decide which form looks best in a crown. Thanks!" },
        sanctuary = { "Thanks! A little extra padding under the fur never hurts.",
            "Now I can take a bit more punishment in any shape. Thanks!" },
        light = { "Thanks! A paladin can patch up my hide a little faster now.",
            "More holy healing for me, fewer herbs to pick out of my fur. Thanks!" },
        salvation = { "Thanks! Now I can make a little less fuss with my claws.",
            "My paws just got a bit quieter. Thanks!" },
        dampen = { "Thanks! Now my fur is a little less flammable.",
            "A little magical weatherproofing for all my forms. Thanks!" },
        amplify = { "Thanks! Now my own heals pack a little more punch on me.",
            "More healing per pawful! Thanks!" },
    },
    PALADIN = {
        fortitude = { "Thanks! There's a little more of me for the Light to look after now.",
            "Now I can wait a bit longer before reaching for my bubble. Thanks!" },
        intellect = { "Thanks! The fine print in my oath finally makes sense.",
            "Now I can count my blessings without losing track. Thanks!" },
        mark = { "Thanks! A bit of nature to go with all that holy armor.",
            "Now my whole character sheet looks blessed. Thanks!" },
        thorns = { "Thanks! My armor just learned a new way to judge people.",
            "Now anyone who punches me gets an immediate lesson in repentance. Thanks!" },
        spirit = { "Thanks! I can catch my breath between blessings a little faster.",
            "My prayers just got a little more mileage. Thanks!" },
        ward = { "Thanks! Now I can stand firm without clenching every buckle on my armor.",
            "A little extra courage to go with the whole righteous knight thing. Thanks!" },
        shadow = { "Thanks! Now I've got a little more Light between me and the dark.",
            "My armor just got a little better at keeping the shadows out. Thanks!" },
        might = { "Thanks! Now I can put a little more weight behind a righteous swing.",
            "My gauntlets just got a lot more persuasive. Thanks!" },
        wisdom = { "Thanks! More mana to pass the blessings along.",
            "Now the Light can pick up a little of my mana bill. Thanks!" },
        kings = { "Thanks! I went from serving the crown to wearing it.",
            "Now I can finally knight myself. Thanks!" },
        sanctuary = { "Thanks! Another layer of protection under all this holy hardware.",
            "Now I can take a few more hits before I need a bubble. Thanks!" },
        light = { "Thanks! Now I get a little extra out of my own holy heals.",
            "You just made my favorite emergency heal a little more miraculous. Thanks!" },
        salvation = { "Thanks! My holy glow just got a little less conspicuous.",
            "Now I can swing for justice a little more discreetly. Thanks!" },
        dampen = { "Thanks! A little extra spell protection for the gaps in my armor.",
            "Now my armor won't double as an oven quite so easily. Thanks!" },
        amplify = { "Thanks! Now I can give myself a bigger dose of the Light.",
            "Bigger heals and bigger fireballs? Good thing I believe in bubbles. Thanks!" },
    },
    SHAMAN = {
        fortitude = { "Thanks! Now I can take a bigger hit without seeing my ancestors.",
            "My ancestors can wait a little longer for a visit. Thanks!" },
        intellect = { "Thanks! I finally figured out which totem goes where.",
            "Now I can tell what the wind's been trying to say. Thanks!" },
        mark = { "Thanks! A little of everything suits an elemental type like me.",
            "Now I feel a little closer to every element at once. Thanks!" },
        thorns = { "Thanks! Now I've got a little extra bite to go with my wolf form.",
            "I can finally fight back just by standing still like a totem. Thanks!" },
        spirit = { "Thanks! Now I can recharge while I sort out my totems.",
            "A little extra recovery and I didn't even have to ask my ancestors. Cheers!" },
        ward = { "Thanks! Now I can stand as steady as a totem.",
            "I finally have the nerve to ask the spirits for a straight answer. Thanks!" },
        shadow = { "Thanks! A little extra cover against the less friendly spirits.",
            "My ancestors will be glad I've got a little more protection from the dark. Thanks!" },
        might = { "Thanks! My next swing should register with the earth spirits.",
            "Now I can carry all my totems in one arm. Thanks!" },
        wisdom = { "Thanks! A bit more mana to keep the elements happy.",
            "Now I can afford a few more conversations with the spirits. Thanks!" },
        kings = { "Thanks! I just got promoted from speaking to the elements to ruling them.",
            "Now I can appoint a whole council of totems. Thanks!" },
        sanctuary = { "Thanks! I feel a little closer to solid rock now.",
            "A little more earth in my armor never hurts. Thanks!" },
        light = { "Thanks! Now a paladin can patch me up a little faster than the spirits.",
            "Extra holy healing? My ancestors will appreciate the help. Thanks!" },
        salvation = { "Thanks! My thunder just got a little less attention-grabbing.",
            "Now I can let the elements take the blame for my lightning. Thanks!" },
        dampen = { "Thanks! A little insurance against the business end of a lightning bolt.",
            "My hair finally has a fighting chance against incoming lightning. Thanks!" },
        amplify = { "Thanks! My own healing waves go a little further on me now.",
            "Now I know to catch the healing wave and duck the lightning. Thanks!" },
    },
}
local noMana = {
    "Thanks! I finally understand why the blue potions weren't helping.",
    "Thanks! Now I've got the good sense to save my gold on water.",
    "My blue bar is still missing, but I appreciate the thought!",
    "Thanks! I'm wise enough to leave the mana potions for the casters now.",
    "Now I know which drinks to pass to the healers. Cheers!",
    "Thanks! All this wisdom and still no place to put the mana.",
    "I finally understand why my spellbook is so light on spells. Thanks!",
    "Thanks! If I ever grow a mana bar, I'm all set.",
}
local emotes = { "THANK", "LOVE", "CHEER" }

-- Split shared catalog families here without changing reminder or spell selection rules.
local themeByRoot = {
    [19740] = "might",     [25782] = "might",
    [19742] = "wisdom",    [25894] = "wisdom",
    [20217] = "kings",     [25898] = "kings",
    [20911] = "sanctuary", [25899] = "sanctuary",
    [19977] = "light",     [25890] = "light",
    [1038] = "salvation",  [25895] = "salvation",
    [604] = "dampen",      [1008] = "amplify",
}

local function Draw(lines)
    local n = lines.left or #lines
    if n == 0 then
        -- The previous cycle ended at index one.
        n = #lines
        local other = math.random(2, n)
        lines[other], lines[n] = lines[n], lines[other]
    else
        local i = math.random(n)
        lines[i], lines[n] = lines[n], lines[i]
    end
    lines.left = n - 1
    return lines[n]
end

local readable = Suite.IsReadable
local function Clean(s)
    return readable(s) and type(s) == "string" and #s > 0 and not s:find("[%c|]")
end

-- Localized names also match higher ranks. Ignore passive party auras and procs.
local function Families()
    local names = {}
    for _, family in ipairs(Suite.BuffCatalog) do
        if family.group and not family.party then
            for _, id in ipairs(family.roots) do
                local name = C_Spell.GetSpellName(id)
                if Clean(name) then names[name] = themeByRoot[id] or family.key end
            end
        end
    end
    return names
end

-- Rank IDs from TrainingCatalogData and the Gift ranks from BuffCatalog.
-- A missing localized root name at login must not hide later ranks.
local markRanks = {
    [1126]=true, [5232]=true, [6756]=true, [5234]=true, [8907]=true,
    [9884]=true, [9885]=true, [21849]=true, [21850]=true,
}

local function PlayerClass()
    if type(UnitClass) ~= "function" then return end
    local ok, _, token = pcall(UnitClass, "player")
    if ok and Clean(token) then return token end
end

local function Message(family)
    local pool = themed[family]
    if not pool then return Draw(general) end
    -- Start each set of five themed responses with a class joke.
    pool.turn = ((pool.turn or 0) + 1) % 6
    if pool.turn == 0 then return Draw(general) end
    local token = PlayerClass()
    local personal = classLines[token]
    if pool.turn == 1 and personal and personal[family] then return Draw(personal[family]) end
    if family == "wisdom" then
        if not personal then return Draw(general) end
        if token == "WARRIOR" or token == "ROGUE" then return Draw(noMana) end
    end
    return Draw(pool)
end

local recent, nextSend = {}, 0
local function OutsideGroup(guid, category)
    if not readable(category) or type(category) ~= "number" then return false end
    local member = C_PartyInfo.IsGUIDInGroup(guid, category)
    return readable(member) and member == false
end

local function Respond(aura, family, now)
    local id = aura.auraInstanceID
    if not readable(id) or type(id) ~= "number" then return false, "thanksMarkUnknown" end
    local guid = C_UnitAuras.GetAuraCasterGUID("player", id)
    if not Clean(guid) or not guid:match("^Player%-") then return false, "thanksMarkUnknown" end
    local me = UnitGUID("player")
    if not Clean(me) or guid == me then return false, "thanksMarkSelfOrUnknown" end
    if (recent[guid] or 0) > now then return false, "thanksMarkRepeat" end
    if not OutsideGroup(guid, LE_PARTY_CATEGORY_HOME) or not OutsideGroup(guid, LE_PARTY_CATEGORY_INSTANCE) then return false, "thanksMarkGroupOrUnknown" end
    local _, _, _, _, _, name, realm = GetPlayerInfoByGUID(guid)
    if not Clean(name) or not readable(realm) or type(realm) ~= "string" or realm:find("[%c|]") then return false, "thanksMarkUnknown" end
    local target = realm == "" and name or name .. "-" .. realm:gsub("%s", "")
    local chat = C_ChatInfo
    local locked = chat.InChatMessagingLockdown()
    if not readable(locked) or locked ~= false or type(chat.SendChatMessage) ~= "function" then return false, "thanksMarkChatLocked" end
    local message = Message(family)

    -- Never fall back to public chat or retry a rejected whisper.
    for key, expiry in pairs(recent) do if expiry <= now then recent[key] = nil end end
    recent[guid], nextSend = now + 600, now + 5
    chat.SendChatMessage(message, "WHISPER", nil, target)
    if type(chat.PerformEmote) == "function" then chat.PerformEmote(Draw(emotes), target) end
    return true
end

local function OnAura(_, event, unit, update)
    if event ~= "UNIT_AURA" or not Thanks.names or not Suite.db.autoThanks then return end
    if not readable(unit) or unit ~= "player" or not readable(update) or type(update) ~= "table"
        or not readable(update.isFullUpdate) or update.isFullUpdate ~= false then return end
    local combat = InCombatLockdown()
    if not readable(combat) or combat ~= false then return end
    local count = Suite.CountActivity
    -- Updates can include refreshes. Never respond to them or inspect their caster.
    local updated = update.updatedAuraInstanceIDs
    if count and Thanks.lastMark and readable(updated) and type(updated) == "table" then
        for _, id in ipairs(updated) do
            if readable(id) and id == Thanks.lastMark then count("thanksMarkUpdated"); break end
        end
    end
    local added = update.addedAuras
    if not readable(added) or type(added) ~= "table" then return end
    local now = GetTime()
    if not readable(now) or type(now) ~= "number" or (now < nextSend and not count) then return end
    for _, aura in ipairs(added) do
        if readable(aura) and type(aura) == "table" and readable(aura.isHelpful) and aura.isHelpful == true and Clean(aura.name) then
            local family = Thanks.names[aura.name]
            if not family and readable(aura.spellId) and type(aura.spellId) == "number" and markRanks[aura.spellId] then
                family = "mark"
                if count then count("thanksMarkRankFallback") end
            end
            local track = count and family == "mark"
            if track then
                local id = aura.auraInstanceID
                Thanks.lastMark = readable(id) and type(id) == "number" and id or nil
                count("thanksMarkAdded")
            end
            if family and now >= nextSend then
                local sent, reason = Respond(aura, family, now)
                if track then count(sent and "thanksMarkAttempt" or reason) end
                if sent then return end
            elseif track then count("thanksMarkGlobalCooldown") end
        end
    end
end

function Thanks:Apply()
    if not Suite.db.autoThanks then
        if self.events then self.events:UnregisterAllEvents() end
        self.names, self.lastMark = nil, nil
    elseif not self.names and C_Spell and C_Spell.GetSpellName and C_UnitAuras and C_UnitAuras.GetAuraCasterGUID
        and C_PartyInfo and C_PartyInfo.IsGUIDInGroup and GetPlayerInfoByGUID and C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
        self.events = self.events or CreateFrame("Frame")
        self.names = Families()
        self.events:SetScript("OnEvent", function(...)
            local ok = pcall(OnAura, ...)
            if not ok and Suite.CountActivity then Suite.CountActivity("thanksHandlerError") end
        end)
        self.events:RegisterUnitEvent("UNIT_AURA", "player")
    end
end
