extends RefCounted
# Each range is appended in order. The save and lobby IDs depend on this order.
# [source cut, display name, main textile, second channel, description]
const STREET = [
	["h_casual_jacket_a","Windbreaker","relay","e1d4ac","A chevron shell with a light lining."],
	["h_casual_jacket_b","Varsity Blouson","varsity","ebd7b2","Contrast sleeves and a collegiate ribbed hem."],
	["h_track_jacket_a","Velodrome","turbo","234567","A cycling warm-up in three panels."],
	["h_casual_shirt_a","Lumber Shirt","lumber","322c2c","Heavy red flannel with a broad check."],
	["h_casual_shirt_b","Bowling Shirt","lanes","41293b","A short-sleeve shirt with two racing panels."],
	["h_worker_jacket_a","Freight Handler","freight","714232","A high-visibility jacket with twin bands."],
	["b_overalls_top","Pit Mechanic","pit","c5c2ad","Bib overalls with a separate work shirt."],
	["h_coveralls_top","Signal Crew","signal","56453a","A one-piece rescue suit with safety stripes."],
	["h_leather_jacket_a","Motor Club","racer","e25531","An old riding jacket with a competition stripe."],
	["b_jacket_c","Riverside Blazer","hound","522031","Houndstooth tailoring over a dark shirt."],
	["h_formal_jacket","The Bookkeeper","ledger","f0e7d2","Pinstripe tailoring with a striped tie."],
	["h_formal_jacket_db","Old Quarter","briar","dcceaa","Double-breasted windowpane wool suit."],
	["h_formal_shirt","Closing Time","office","292f3c","Striped dress shirt with a patterned tie."],
	["vip/h_boss_jacket_a","Silk District","claret","ede0c2","A broad lapel suit with a patterned tie."],
	["vip/h_boss_jacket_b","Ivory Club","ivory","35252c","A cream dinner suit with dark shirting."],
	["b_sweatshirt_b","Alpine Pullover","alpine","263c56","A Nordic yoke and contrasting collar."],
	["b_denim_jacket_b","Patchwork Trucker","patch","d7bf89","Mixed indigo panels and brass hardware."],
	["b_leather_coat_b","Night Clerk","ink","bf8152","A long dark coat with a warm lining."]
]
const AFTER = [
	["b_leather_jacket_a","Road Captain","chequer","cd9f39","Checkered racing leathers."],
	["b_leather_jacket_b","Sunset Rider","sunset","ab6029","Horizontal sunset bands on brown leather."],
	["b_leather_jacket_c","Black Cherry","cherry","e8cb9c","Oxblood leather with contrasting shirting."],
	["b_leather_jacket_d","Glass House","glass","374257","An ice-blue snakeskin print over dark layers."],
	["b_jacket_a","Chess Club","check","8f333d","A strong overcheck with wine-colored trim."],
	["b_jacket_b","Havana Blazer","cigar","d4bc93","Honey linen with tobacco stripes."],
	["b_jacket_d","Midnight Bomber","horizon","e4b15c","A split-color shell and knitted cuffs."],
	["b_denim_jacket_a","Acid Wash","acid","994029","Cloudy, stonewashed denim."],
	["b_denim_jacket_b","Railway Coat","rail","bd6a3b","Hickory stripe denim with copper trim."],
	["b_track_jacket","Race Team","speed","d5cdad","A track top with diagonal racing stripes."],
	["b_track_jacket_ss","Arcade Team","arcade","d66c8b","Geometric sportswear with short sleeves."],
	["b_leather_coat","Private Eye","detective","412b24","A belted tan coat in fine herringbone."],
	["b_leather_coat_b","Night Train","velvet","dfb15d","Deep purple velvet with a quilt pattern."],
	["b_shirt_rolled","Billiard Hall","pool","ede1c7","A green tartan shirt with rolled sleeves."],
	["b_shirt","The Gambler","cards","ab422c","Diamond-print cotton with a leather watch."],
	["b_sweatshirt_a","Regatta","sail","c0482c","Wide sailor stripes with red trim."],
	["b_sweatshirt_b","Goalkeeper","keeper","21282d","A bright jersey with a dark inset."],
	["b_coveralls_top","Motor Works","garage","a18a50","A full-length mechanic suit with a red yoke."]
]
const DENIM = [
	["b_sweat_pants","Dock Joggers","ash","e1d4ac","Soft grey fleece and dark boots."],
	["h_track_pants","Sidewinders","relay","e0c78f","Teal warm-ups with contrast leg stripes."],
	["h_jeans_pants","Painter Jeans","patch","a47349","Patched work jeans and a tan belt."],
	["h_formal_pants","Bookkeeper Slacks","bank","292822","Tailored pinstripe trousers."],
	["b_track_pants_b","Circuit Pants","turbo","eee1ca","Panelled runners with adjustable socks."],
	["b_chino_pants_b","Freight Trousers","freight","452f29","Banded workwear and low-top sneakers."],
	["b_jeans_pants_b","Railway Jeans","sidetrack","67442e","Narrow stripes with a leather belt."],
	["b_track_pants","Race Bottoms","speed","bd433d","Racing stripes and bright trainers."],
	["b_track_pants_b","Arcade Bottoms","arcade","b65582","Geometric warm-ups with sports socks."],
	["b_chino_pants","High Roller","check","302624","Bold checks on pleated chinos."],
	["b_chino_pants_b","Shore Leave","detective","68402c","Tan herringbone with trainers."],
	["b_jeans_pants","Stonewash Jeans","acid","442e2c","Faded denim with a dark leather belt."],
	["b_jeans_pants_b","Road Jeans","road","a96835","Black denim with a racing side seam."],
	["b_dress_pants","Nightlife Slacks","velvet","261b29","Quilted evening trousers."]
]
const FIELD = [
	["obr/p_top_fsnp_o","Border Patrol","birch","5b6747","Patrol rig and birch-pattern fatigues."],
	["obr/p_top_fsnp_ss_o","Delta Patrol","reeds","605737","Rolled sleeves and marsh camouflage."],
	["obr/p_top_vera_o","Winter Detail","snow","68757d","A Vera carrier over snow camouflage."],
	["obr/p_top_vera_ss_o","Dry Steppe","dune","9c7f52","Short desert fatigues with a Vera carrier."],
	["obr/p_top_kaskad_o","Forest Ranger","forest","4d563c","Woodland smock with a Kaskad vest."],
	["obr/p_top_kaskad_ss_o","Granite Team","granite","42484c","A grey splinter uniform with short sleeves."],
	["obr/p_top_bzh_o","River Crossing","delta","3c5555","A river patrol uniform with heavy webbing."],
	["obr/p_top_bzh_ss_o","Checkpoint","ochre","766840","Sand and ochre fatigues with a heavy vest."],
	["obr/p_top_lv_o","Harbor Watch","harbor","c56c2e","An orange flotation vest over navy stripes."],
	["obr/p_top_lv_ss_o","Coast Patrol","coast","bf8636","A yellow flotation vest with short sleeves."],
	["p_top_kaskad_big","Mountain Unit","pine","535940","A tall load-bearing vest over alpine fleck."],
	["p_top_kaskad_big_ss","Mountain Scout","ridge","65563f","A field vest and short rock-pattern sleeves."],
	["p_top_fsnp","Night Patrol","slate","272c36","Navy fatigues and a dark patrol vest."]
]
const RESPONSE = [
	["p_top_fsnp_ss","Traffic Detail","traffic","ccd34a","A high-visibility patrol rig and short sleeves."],
	["p_top_vera_c","Cold Front","ice","586f7a","Blue fractured camouflage and a Vera carrier."],
	["p_top_vera_ss_c","Signal Unit","signal","3c444b","Rescue orange with a graphite carrier."],
	["p_top_kaskad","Urban Search","city","474749","Kaskad rig over concrete camouflage."],
	["p_top_kaskad_ss","Quarry Detail","quarry","675942","A clay-pattern shirt under a field rig."],
	["p_top_lv","Rescue Diver","rescue","da5030","Color-block sleeves and a safety vest."],
	["p_top_lv_ss","Port Authority","port","324653","A deep blue vest and striped sailor shirt."],
	["p_top_bzh","Sentry","sentry","30333c","Dark watch uniform with marked upper arms."],
	["p_top_bzh_ss","Motor Pool","garage","5a5a55","A short engineer uniform with webbing."],
	["p_top_kora","Black Ice","night","282c34","Low-contrast navy fleck under a long coat."],
	["p_top_kora_ss","Fire Watch","ember","683836","Red urban camouflage with a long vest."],
	["p_demi_vera_c","Whiteout","whiteout","59646b","Winter jacket with a dark padded carrier."],
	["p_demi_bzh_c","Deep Woods","spruce","40462c","Padded woodland jacket with field webbing."]
]
const BOOTS = [
	["p_pants_c_c","Ranger Leggings","forest","393932","Field pants with fitted shin guards."],
	["obr/p_pants_a_o","Desert Trousers","dune","57482c","Sand fatigues with high boots."],
	["p_pants_demi_c","Winter Trousers","snow","4a5558","Padded snow trousers and grey boots."],
	["p_pants_c_c","Riot Trousers","city","21232c","Urban camouflage and shin protection."],
	["p_pants_a_c","Rescue Trousers","rescue","383831","Dark trousers with safety bands."],
	["p_pants_demi_c","Night Trousers","night","28242b","Padded navy fleck trousers."]
]
const HATS = [
	["Dock Beanie","cc5827","efcd92","Knit wool with a folded cuff."],
	["Club Cap","852d3d","efe1bc","A six-panel baseball cap."],
	["Angler Bucket","38573f","b9a672","A downward brim and a wide hat band."],
	["Newsboy","876047","49362c","A paneled cap with a short peak."],
	["Trapper","41404b","d1b98b","A warm winter hat with fur ear flaps."],
	["Courier","197e82","edb446","A backward snapback with a bright strap."]
]
const HELMETS = [
	["Vityaz Dispatch","353e49","c0904d","Single ear headset with a boom mic."],
	["Vityaz Roadblock","696e52","b79652","Raised goggles on an open shell."],
	["Sfera Survey","94502e","d3ac59","Three lamps mounted on a brow plate."],
	["STSh Relay","455e49","b6ac82","Side receiver with a blade antenna."],
	["Kolpak Observer","4c5864","a48f6b","A side recorder and battery pack."],
	["Titan Beacon","a79c7c","bf5832","Two lamps mounted at the temples."],
	["Titan Perimeter","324850","89937b","A wide pair of protective goggles."],
	["Maska Control","4a473f","a37349","Twin defenders and a rear aerial."],
	["Maska Patrol","625845","b89b65","A forward-facing helmet camera."],
	["Vityaz Night Watch","292e3b","6f888c","A side torch with rear battery."],
	["Vityaz Rescue","b64529","e7c658","A broad brow lamp and markings."],
	["Sfera Operator","566148","bf9356","A headset, receiver and boom mic."],
	["STSh Driver","9b8658","43372c","A tinted wraparound goggle frame."],
	["Kolpak Signal","5c695e","bcb386","A dual aerial radio unit."],
	["Titan Witness","4e596e","a7c7be","Side recorder and identification band."],
	["Titan Range","635846","a58258","Dual ear protection with a boom mic."],
	["Maska Search","794031","e4bc58","A search lamp and a side radio."],
	["Maska Summit","aeb5ac","64747a","Vented goggles worn above the eyes."]
]
const MISCHIEF = [
	["h_casual_shirt_a","Little Visitors","alien","36482f","Alien visitors on a midnight shirt."],
	["b_denim_jacket_a","Porcelain Palace","pipes","17465b","Bathroom tiles with very questionable plumbing."],
	["h_casual_shirt_b","Sushi Special","koi","c34624","A school of fish on a summer shirt."]
]
const LOUNGE = [
	["b_sweat_pants","Lunar Lounge","orbs","344545","Anti-gravity bubbles and stars."],
	["b_chino_pants_b","Pipe Dreams","tiles","bd4928","Tiled trousers with copper piping."],
	["b_track_pants","Fish Sticks","waves","ee8744","A rolling tide with a citrus stripe."]
]
const PARADE = [
	["p_top_lv","Bath Time","duck","365975","One giant rubber duck on a flotation vest."],
	["p_top_lv_ss","Bumper Patrol","motor","364562","The front end of a tiny patrol car."],
	["p_demi_c","Mission Control","planet","ecd6bd","A ringed planet on a padded space suit."]
]
const PARADE_PANTS = [
	["p_pants_demi_c","Splash Zone","suds","e99a29","Soapy bubbles and yellow boots."],
	["p_pants_c_c","Traffic Jam","trafficjam","212632","Checkered legs with red and blue racing bands."],
	["p_pants_a_c","Moon Walk","space","cecfc0","Starfield fatigues with lunar boots."]
]
const GAGS = [
	["Bubble Trouble","45bfb6","c2e857","A glass bong worn as a hat."],
	["Drain Brain","ba372e","e4af69","A plunger with an unusually good seal."],
	["Catch of the Day","f17c54","ffdfab","A whole fish, fresh from the river."],
	["Whirlybird","df393b","2877ce","Spins and gives you a giant lollipop at spawn."]
]
const MASCOTS = [
	["Duck Patrol","29506c","eee4a9","A rubber duck riding in a life ring."],
	["Rush Hour","3f4654","e0dcc7","A miniature red and blue light bar."],
	["Deep Space","45475c","f4a545","A satellite dish with twin aerials."]
]
