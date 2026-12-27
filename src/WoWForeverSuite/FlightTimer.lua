local _, Suite = ...
local Flight = {}
Suite.FlightTimer = Flight

-- Directed flight distances in yards, keyed by origin node * 10000 + destination.
-- Each length is followed by optional departure and approach checkpoints
-- (world, north, west, yards along leg). Adapted from DockWatch 3.1.5,
-- DockWatchFlightData and DockWatchFlightPoints (build 69913). MIT notice below.
local paths = {
    [20004] = { 2345, 0, -8954, 454, 120, 0, -10580, 1079, 2280 },
    [20005] = { 3393, 0, -8949, 460, 120, 0, -9438, -2154, 3300 },
    [20006] = { 7825, 0, -8954, 459, 120, 0, -4750, -1127, 7740 },
    [20012] = { 3499, 0, -8951, 452, 120, 0, -10523, -1187, 3420 },
    [20019] = { 7377, 0, -8947, 453, 120, 0, -14372, 427, 7260 },
    [20045] = { 5333, 0, -8957, 473, 120, 0, -11150, -3346, 5220 },
    [20071] = { 4771, 0, -8947, 453, 120, 0, -8285, -2788, 4680 },
    [40002] = { 2470, 0, -10562, 1127, 120, 0, -8898, 448, 2400 },
    [40005] = { 3916, 0, -10536, 1032, 120, 0, -9447, -2173, 3840 },
    [40012] = { 2918, 0, -10628, 1134, 120, 0, -10553, -1186, 2820 },
    [40019] = { 5603, 0, -10648, 1141, 120, 0, -14406, 432, 5520 },
    [50002] = { 3407, 0, -9532, -2217, 120, 0, -8917, 415, 3300 },
    [50004] = { 4031, 0, -9534, -2217, 120, 0, -10579, 1079, 3960 },
    [50012] = { 1827, 0, -9537, -2228, 120, 0, -10487, -1191, 1740 },
    [50071] = { 1847, 0, -9370, -2340, 120, 0, -8276, -2796, 1740 },
    [53276] = { 3996, 0, -9392, -2333, 120, 0, -9039, -4899, 3900 },
    [60002] = { 6366, 0, -4857, -1057, 120, 0, -8881, 438, 6300 },
    [60007] = { 3888, 0, -4857, -1057, 120, 0, -3764, -884, 3780 },
    [60008] = { 3072, 0, -4857, -1057, 120, 0, -5411, -2859, 3000 },
    [60014] = { 8002, 0, -4856, -1058, 120, 0, -794, -532, 7920 },
    [60016] = { 7677, 0, -4857, -1057, 120, 0, -1327, -2454, 7560 },
    [60043] = { 9022, 0, -4857, -1057, 120, 0, 210, -1998, 8940 },
    [60059] = { 3826, 0, -4751, -1090, 120, 30, 473, -41, 3720 },
    [60066] = { 8950, 0, -4843, -1082, 120, 0, 910, -1489, 8880 },
    [60067] = { 10551, 0, -4855, -1058, 120, 0, 2228, -5238, 10440 },
    [60074] = { 2620, 0, -4851, -1062, 120, 0, -6649, -1144, 2520 },
    [70006] = { 2685, 0, -3850, -750, 120, 0, -4740, -1120, 2580 },
    [70008] = { 4920, 0, -3789, -899, 120, 0, -5329, -2985, 4800 },
    [70014] = { 3228, 0, -3731, -859, 120, 0, -818, -532, 3120 },
    [70016] = { 3407, 0, -3727, -858, 120, 0, -1302, -2439, 3300 },
    [80006] = { 3308, 0, -5509, -2870, 120, 0, -4759, -1141, 3240 },
    [80007] = { 4608, 0, -5475, -3020, 120, 0, -3772, -887, 4500 },
    [80016] = { 4932, 0, -5477, -3019, 120, 0, -1289, -2466, 4860 },
    [83276] = { 5587, 0, -5351, -2875, 120, 0, -9061, -4881, 5520 },
    [100011] = { 3383, 0, 374, 1469, 120, 0, 1609, 219, 3300 },
    [100013] = { 2893, 0, 378, 1480, 120, 0, -71, -885, 2820 },
    [110010] = { 3211, 0, 1633, 239, 120, 0, 552, 1587, 3120 },
    [110013] = { 4266, 0, 1633, 240, 120, 0, -61, -883, 4200 },
    [110017] = { 9095, 0, 1633, 240, 120, 0, -1006, -3505, 9000 },
    [110021] = { 15150, 0, 1637, 240, 120, 0, -6613, -2272, 15060 },
    [110060] = { 486, 30, -1309, -647, 120, 30, -1373, -361, 420 },
    [110068] = { 7962, 0, 1632, 238, 120, 0, 2287, -5200, 7860 },
    [110076] = { 8680, 0, 1627, 236, 120, 0, -558, -4784, 8580 },
    [120002] = { 2652, 0, -10491, -1161, 120, 0, -8891, 433, 2580 },
    [120004] = { 2816, 0, -10523, -1151, 120, 0, -10535, 1086, 2700 },
    [120005] = { 1798, 0, -10480, -1158, 120, 0, -9461, -2142, 1680 },
    [120019] = { 5182, 0, -10580, -1173, 120, 0, -14406, 440, 5100 },
    [120045] = { 2940, 0, -10469, -1187, 120, 0, -11152, -3395, 2880 },
    [130010] = { 3022, 0, -57, -760, 120, 0, 412, 1496, 2940 },
    [130011] = { 4230, 0, 73, -778, 120, 0, 1615, 221, 4140 },
    [130017] = { 3578, 0, -56, -761, 120, 0, -1016, -3506, 3480 },
    [130076] = { 5968, 0, -61, -766, 120, 0, -556, -4760, 5880 },
    [140006] = { 6249, 0, -728, -624, 120, 0, -4760, -1137, 6180 },
    [140007] = { 3316, 0, -738, -633, 120, 0, -3796, -723, 3240 },
    [140016] = { 2222, 0, -735, -631, 120, 0, -1290, -2480, 2160 },
    [140043] = { 2165, 0, -738, -631, 120, 0, 226, -2009, 2100 },
    [140066] = { 2439, 0, -735, -633, 120, 0, 984, -1467, 2340 },
    [160006] = { 8215, 0, -1197, -2617, 120, 0, -4752, -1109, 8100 },
    [160007] = { 3809, 0, -1192, -2610, 120, 0, -3716, -756, 3720 },
    [160008] = { 5149, 0, -1199, -2620, 120, 0, -5477, -3008, 5040 },
    [160014] = { 2617, 0, -1196, -2613, 120, 0, -808, -530, 2520 },
    [160043] = { 2178, 0, -1192, -2609, 120, 0, 213, -2001, 2100 },
    [170011] = { 7844, 0, -935, -3384, 120, 0, 1626, 229, 7740 },
    [170013] = { 3538, 0, -882, -3387, 120, 0, -113, -880, 3420 },
    [170021] = { 7827, 0, -914, -3376, 120, 0, -6608, -2263, 7740 },
    [170076] = { 2745, 0, -896, -3380, 120, 0, -702, -4641, 2640 },
    [173203] = { 9845, 0, -914, -3376, 120, 0, -7986, -4782, 9780 },
    [180020] = { 3095, 0, -14341, 559, 120, 0, -12383, 231, 3000 },
    [180021] = { 12438, 0, -14356, 584, 120, 0, -6618, -2255, 12360 },
    [180056] = { 8051, 0, -14383, 610, 120, 0, -10420, -3330, 7980 },
    [190002] = { 6636, 0, -14380, 427, 120, 0, -8911, 425, 6540 },
    [190004] = { 5502, 0, -14380, 443, 120, 0, -10731, 1022, 5400 },
    [190012] = { 5308, 0, -14366, 450, 120, 0, -10550, -1190, 5220 },
    [200018] = { 2436, 0, -12401, 263, 120, 0, -14381, 583, 2340 },
    [200021] = { 9904, 0, -12385, 249, 120, 0, -6623, -2241, 9840 },
    [200056] = { 6219, 0, -12431, 233, 120, 0, -10431, -3350, 6120 },
    [210011] = { 15070, 0, -6752, -2203, 120, 0, 1596, 217, 15000 },
    [210017] = { 7945, 0, -6752, -2196, 120, 0, -994, -3513, 7860 },
    [210018] = { 12622, 0, -6738, -2218, 120, 0, -14398, 577, 12540 },
    [210020] = { 9462, 0, -6751, -2213, 120, 0, -12378, 231, 9360 },
    [210056] = { 8521, 0, -6744, -2211, 120, 0, -10432, -3317, 8460 },
    [210070] = { 2630, 0, -6746, -2197, 120, 0, -7610, -2195, 2520 },
    [210075] = { 1709, 0, -6747, -2207, 120, 0, -6632, -1056, 1620 },
    [213203] = { 3860, 0, -6749, -2196, 120, 0, -8000, -4781, 3780 },
    [220023] = { 6351, 1, -1311, 45, 120, 1, 1695, -4392, 6240 },
    [220025] = { 4810, 1, -1307, 12, 120, 1, -407, -2540, 4740 },
    [220029] = { 5513, 1, -1304, 78, 120, 1, 916, 948, 5400 },
    [220030] = { 6168, 1, -1300, 23, 120, 1, -5314, -2366, 6060 },
    [220038] = { 4790, 1, -1294, 93, 120, 1, -1687, 3209, 4680 },
    [220040] = { 8769, 1, -1300, 23, 120, 1, -7003, -3741, 8700 },
    [220042] = { 7629, 1, -1288, 99, 120, 1, -4371, 161, 7560 },
    [220044] = { 8144, 1, -1302, 5, 120, 1, 3590, -4333, 8040 },
    [220055] = { 7268, 1, -1305, 31, 120, 1, -3084, -2843, 7200 },
    [220077] = { 2637, 1, -1295, 3, 120, 1, -2336, -1775, 2520 },
    [230022] = { 6822, 1, 1604, -4228, 120, 1, -1103, -8, 6720 },
    [230025] = { 3335, 1, 1604, -4229, 120, 1, -357, -2553, 3240 },
    [230040] = { 12586, 1, 1580, -4359, 120, 1, -6970, -3728, 12480 },
    [230044] = { 2995, 1, 1594, -4232, 120, 1, 3559, -4360, 2880 },
    [230048] = { 7650, 1, 1591, -4237, 120, 1, 5129, -269, 7560 },
    [230053] = { 9753, 1, 1594, -4237, 120, 1, 6718, -4598, 9660 },
    [230055] = { 6934, 1, 1593, -4241, 120, 1, -3094, -2903, 6840 },
    [230061] = { 2726, 1, 1596, -4247, 120, 1, 2233, -2564, 2640 },
    [250022] = { 5519, 1, -399, -2685, 120, 1, -1079, 20, 5400 },
    [250023] = { 4301, 1, -478, -2708, 120, 1, 1721, -4383, 4200 },
    [250029] = { 4520, 1, -408, -2686, 120, 1, 941, 968, 4440 },
    [250030] = { 5566, 1, -528, -2655, 120, 1, -5337, -2339, 5460 },
    [250040] = { 9216, 1, -480, -2711, 120, 1, -6989, -3720, 9120 },
    [250042] = { 7647, 1, -534, -2651, 120, 1, -4337, 170, 7560 },
    [250044] = { 5092, 1, -476, -2707, 120, 1, 3597, -4323, 4980 },
    [250048] = { 7675, 1, -399, -2682, 120, 1, 5153, -263, 7560 },
    [250055] = { 4927, 1, -528, -2658, 120, 1, -3124, -2898, 4860 },
    [250058] = { 6956, 1, -397, -2685, 120, 1, 3483, 968, 6840 },
    [250061] = { 4917, 1, -472, -2710, 120, 1, 2201, -2572, 4800 },
    [250077] = { 2768, 1, -474, -2707, 120, 1, -2316, -1860, 2700 },
    [250080] = { 1560, 1, -435, -2716, 120, 1, -981, -3773, 1440 },
    [260027] = { 2542, 1, 6368, 670, 120, 1, 8564, 837, 2460 },
    [260028] = { 5342, 1, 6294, 649, 120, 1, 2850, -228, 5280 },
    [260032] = { 20483, 1, 6301, 643, 120, 1, -3856, -4585, 20400 },
    [260033] = { 5470, 1, 6304, 645, 120, 1, 2671, 1518, 5400 },
    [260037] = { 8817, 1, 6291, 635, 120, 1, 116, 1225, 8700 },
    [260041] = { 14268, 1, 6312, 653, 120, 1, -4282, 3373, 14160 },
    [260049] = { 4561, 1, 6367, 667, 120, 1, 7519, -2481, 4500 },
    [260064] = { 9050, 1, 6307, 653, 120, 1, 2669, -3793, 8940 },
    [260065] = { 5758, 1, 6293, 636, 120, 1, 6323, -1928, 5640 },
    [270026] = { 2572, 1, 8531, 827, 120, 1, 6411, 484, 2460 },
    [280026] = { 4462, 1, 2871, -182, 120, 1, 6280, 511, 4380 },
    [280033] = { 4653, 1, 2869, -178, 120, 1, 2668, 1526, 4560 },
    [280064] = { 4467, 1, 2857, -406, 120, 1, 2672, -3815, 4380 },
    [290022] = { 5271, 1, 1040, 1004, 120, 1, -1091, -3, 5160 },
    [290025] = { 4500, 1, 1043, 1008, 120, 1, -374, -2504, 4380 },
    [290038] = { 4354, 1, 860, 1071, 120, 1, -1724, 3198, 4260 },
    [300022] = { 6835, 1, -5507, -2362, 120, 1, -1093, 43, 6720 },
    [300025] = { 5861, 1, -5512, -2365, 120, 1, -415, -2515, 5760 },
    [300040] = { 2810, 1, -5521, -2394, 120, 1, -6968, -3729, 2700 },
    [300042] = { 3729, 1, -5506, -2355, 120, 1, -4356, 180, 3660 },
    [300077] = { 4164, 1, -5518, -2375, 120, 1, -2319, -1838, 4080 },
    [310032] = { 4814, 1, -4569, -860, 120, 1, -3818, -4452, 4740 },
    [310039] = { 5172, 1, -4482, -893, 120, 1, -7202, -3797, 5100 },
    [310041] = { 5393, 1, -4468, -885, 120, 1, -4277, 3387, 5280 },
    [320026] = { 18750, 1, -3836, -4621, 120, 1, 6267, 515, 18660 },
    [320031] = { 4947, 1, -3923, -4555, 120, 1, -4410, -765, 4860 },
    [320037] = { 10087, 1, -3877, -4618, 120, 1, 152, 1270, 10020 },
    [320039] = { 4721, 1, -3931, -4548, 120, 1, -7279, -3815, 4620 },
    [320064] = { 7106, 1, -3714, -4494, 120, 1, 2676, -3817, 7020 },
    [320080] = { 3476, 1, -3870, -4623, 120, 1, -932, -3874, 3360 },
    [330026] = { 5337, 1, 2663, 1573, 120, 1, 6246, 528, 5220 },
    [330028] = { 4691, 1, 2665, 1561, 120, 1, 2772, -247, 4620 },
    [330037] = { 3859, 1, 2601, 1394, 120, 1, 150, 1251, 3780 },
    [340035] = { 5860, 1, -1927, -4909, 120, 0, -14991, 826, 5760 },
    [350020] = { 22400, 0, -12332, 1410, 120, 0, 1827, -463, 22320 },
    [350024] = { 5706, 1, 1343, -5638, 120, 0, 3217, 360, 5640 },
    [360024] = { 750, 0, -7631, -3392, 120, 0, -7831, -3342, 660 },
    [370026] = { 8548, 1, 60, 1406, 120, 1, 6282, 527, 8460 },
    [370032] = { 9258, 1, 38, 1377, 120, 1, -3808, -4455, 9180 },
    [370033] = { 3622, 1, 50, 1404, 120, 1, 2638, 1407, 3540 },
    [370041] = { 7046, 1, 46, 1386, 120, 1, -4299, 3365, 6960 },
    [380022] = { 5386, 1, -1862, 3234, 120, 1, -1094, 15, 5280 },
    [380029] = { 6048, 1, -1708, 3327, 120, 1, 935, 939, 5940 },
    [380042] = { 5918, 1, -1859, 3218, 120, 1, -4375, 280, 5820 },
    [390031] = { 5360, 1, -7201, -3845, 120, 1, -4418, -768, 5280 },
    [390032] = { 4628, 1, -7223, -3852, 120, 1, -3869, -4567, 4560 },
    [390073] = { 5991, 1, -7167, -3632, 120, 1, -6765, 665, 5880 },
    [390079] = { 3129, 1, -7180, -3624, 120, 1, -6181, -1122, 3060 },
    [400022] = { 9188, 1, -7085, -3685, 120, 1, -1131, 30, 9120 },
    [400023] = { 10547, 1, -7099, -3878, 120, 1, 1663, -4395, 10440 },
    [400025] = { 9128, 1, -7092, -3685, 120, 1, -417, -2549, 9060 },
    [400030] = { 2622, 1, -7084, -3684, 120, 1, -5448, -2508, 2520 },
    [400042] = { 6013, 1, -7081, -3689, 120, 1, -4361, 168, 5940 },
    [400055] = { 6717, 1, -7102, -3875, 120, 1, -3038, -2823, 6600 },
    [400072] = { 7035, 1, -7153, -3729, 120, 1, -6847, 772, 6960 },
    [400079] = { 3236, 1, -6982, -3698, 120, 1, -6226, -1136, 3120 },
    [410026] = { 14079, 1, -4436, 3252, 120, 1, 6269, 526, 13980 },
    [410031] = { 4666, 1, -4460, 3266, 120, 1, -4466, -682, 4560 },
    [410037] = { 6881, 1, -4437, 3241, 120, 1, 126, 1245, 6780 },
    [410073] = { 4840, 1, -4289, 3278, 120, 1, -6773, 674, 4740 },
    [420022] = { 7844, 1, -4419, 108, 120, 1, -1097, 6, 7740 },
    [420025] = { 8041, 1, -4467, 138, 120, 1, -414, -2542, 7980 },
    [420030] = { 3235, 1, -4443, 102, 120, 1, -5339, -2330, 3120 },
    [420038] = { 6070, 1, -4529, 211, 120, 1, -1736, 3212, 6000 },
    [420040] = { 6080, 1, -4420, 91, 120, 1, -6996, -3735, 6000 },
    [420072] = { 3938, 1, -4527, 214, 120, 1, -6890, 824, 3840 },
    [430006] = { 7738, 0, 196, -2065, 120, 0, -4856, -1058, 7620 },
    [430014] = { 2060, 0, 196, -2078, 120, 0, -661, -563, 1980 },
    [430016] = { 2284, 0, 196, -2082, 120, 0, -1287, -2477, 2220 },
    [430066] = { 1607, 0, 202, -2084, 120, 0, 863, -1478, 1500 },
    [430067] = { 4974, 0, 220, -2103, 120, 0, 2165, -5324, 4860 },
    [440022] = { 7755, 1, 3642, -4283, 120, 1, -1126, 7, 7680 },
    [440023] = { 3666, 1, 3723, -4459, 120, 1, 1707, -4363, 3600 },
    [440025] = { 5200, 1, 3656, -4287, 120, 1, -354, -2557, 5100 },
    [440048] = { 7049, 1, 3647, -4282, 120, 1, 5078, -250, 6960 },
    [440053] = { 3921, 1, 3659, -4505, 120, 1, 6737, -4593, 3840 },
    [440061] = { 2814, 1, 3647, -4277, 120, 1, 2208, -2565, 2700 },
    [450002] = { 5753, 0, -11009, -3464, 120, 0, -8925, 419, 5640 },
    [450012] = { 2785, 0, -11016, -3436, 120, 0, -10555, -1316, 2700 },
    [450071] = { 6392, 0, -11027, -3472, 120, 0, -8287, -2786, 6300 },
    [460007] = { 6306, 0, -1054, -642, 120, 0, -1100, -485, 6240 },
    [470035] = { 4073, 0, -12461, 880, 120, 1, 1441, -5320, 3960 },
    [480023] = { 7843, 1, 5156, -258, 120, 1, 1711, -4391, 7740 },
    [480025] = { 7285, 1, 5149, -250, 120, 1, -400, -2527, 7200 },
    [480044] = { 7309, 1, 5089, -221, 120, 1, 3555, -4373, 7200 },
    [480053] = { 5753, 1, 5119, -233, 120, 1, 6700, -4595, 5640 },
    [480069] = { 5029, 1, 5168, -273, 120, 1, 7563, -2167, 4920 },
    [490026] = { 4286, 1, 7466, -2371, 120, 1, 6386, 492, 4200 },
    [490052] = { 3934, 1, 7461, -2366, 120, 1, 6704, -4747, 3840 },
    [490065] = { 1869, 1, 7467, -2372, 120, 1, 6266, -1980, 1800 },
    [500036] = { 5006, 0, -3705, 237, 120, 1, -3239, -5256, 4920 },
    [500051] = { 3943, 0, -3019, -198, 120, 1, 5972, 1179, 3840 },
    [510050] = { 4515, 1, 7805, 1344, 120, 1, 7592, 1330, 4440 },
    [520049] = { 3676, 1, 6846, -4640, 120, 1, 7530, -2472, 3600 },
    [520064] = { 5319, 1, 6890, -4696, 120, 1, 2803, -3933, 5220 },
    [520065] = { 3719, 1, 6890, -4690, 120, 1, 6312, -2001, 3600 },
    [523242] = { 4062, 1, 6818, -4820, 120, 1, 4312, -2804, 3960 },
    [530023] = { 9259, 1, 6830, -4718, 120, 1, 1725, -4362, 9180 },
    [530044] = { 4094, 1, 6850, -4710, 120, 1, 3658, -4462, 4020 },
    [530048] = { 5909, 1, 6876, -4520, 120, 1, 5147, -321, 5820 },
    [530069] = { 4066, 1, 6875, -4511, 120, 1, 7576, -2114, 3960 },
    [533242] = { 4086, 1, 6811, -4717, 120, 1, 4336, -2805, 4020 },
    [540024] = { 4511, 1, -4197, 3347, 120, 1, -4197, 3138, 4440 },
    [550022] = { 6835, 1, -3145, -2943, 120, 1, -1102, -21, 6720 },
    [550023] = { 6568, 1, -3090, -2934, 120, 1, 1713, -4377, 6480 },
    [550025] = { 4901, 1, -3150, -2939, 120, 1, -434, -2516, 4800 },
    [550040] = { 6739, 1, -3039, -2826, 120, 1, -7003, -3824, 6660 },
    [560018] = { 7879, 0, -10453, -3170, 120, 0, -14392, 569, 7800 },
    [560020] = { 5703, 0, -10460, -3159, 120, 0, -12373, 187, 5640 },
    [560021] = { 8647, 0, -10516, -3221, 120, 0, -6615, -2242, 8580 },
    [560070] = { 5970, 0, -10459, -3160, 120, 0, -7581, -2225, 5880 },
    [563203] = { 5133, 0, -10451, -3170, 120, 0, -8013, -4780, 5040 },
    [580025] = { 6884, 1, 3485, 960, 120, 1, -389, -2518, 6780 },
    [580061] = { 5070, 1, 3490, 990, 120, 1, 2223, -2549, 4980 },
    [590006] = { 3828, 30, 461, -42, 120, 0, -4749, -1101, 3720 },
    [600011] = { 486, 30, -1365, -412, 120, 30, -1304, -701, 420 },
    [610023] = { 2914, 1, 2196, -2570, 120, 1, 1715, -4378, 2820 },
    [610025] = { 4848, 1, 2195, -2561, 120, 1, -379, -2520, 4740 },
    [610044] = { 2892, 1, 2202, -2568, 120, 1, 3598, -4424, 2820 },
    [610058] = { 5056, 1, 2201, -2529, 120, 1, 3405, 941, 4980 },
    [620027] = { 4621, 1, 7706, -2334, 120, 1, 8587, 848, 4560 },
    [630022] = { 16481, 1, 7741, -2310, 120, 1, -1099, 10, 16380 },
    [640026] = { 9115, 1, 2791, -3796, 120, 1, 6249, 525, 9000 },
    [640028] = { 4629, 1, 2807, -3796, 120, 1, 2766, -260, 4560 },
    [640032] = { 7310, 1, 2808, -3800, 120, 1, -3724, -4493, 7200 },
    [640052] = { 5407, 1, 2831, -3921, 120, 1, 6730, -4756, 5340 },
    [640065] = { 8605, 1, 2765, -3795, 120, 1, 6282, -1920, 8520 },
    [640080] = { 4084, 1, 2787, -3789, 120, 1, -866, -3828, 4020 },
    [650026] = { 5711, 1, 6314, -1936, 120, 1, 6295, 520, 5640 },
    [650049] = { 2042, 1, 6297, -2018, 120, 1, 7464, -2430, 1980 },
    [650052] = { 3646, 1, 6312, -1999, 120, 1, 6692, -4747, 3540 },
    [650064] = { 8575, 1, 6310, -1931, 120, 1, 2705, -3777, 8460 },
    [660006] = { 7882, 0, 1005, -1473, 120, 0, -4764, -1146, 7800 },
    [660014] = { 2586, 0, 1023, -1468, 120, 0, -669, -563, 2520 },
    [660043] = { 1990, 0, 921, -1521, 120, 0, 220, -2001, 1920 },
    [660067] = { 4419, 0, 963, -1533, 120, 0, 2193, -5286, 4320 },
    [670006] = { 11164, 0, 2226, -5232, 120, 0, -4788, -1118, 11100 },
    [670043] = { 4927, 0, 2293, -5227, 120, 0, 267, -2067, 4860 },
    [670066] = { 4509, 0, 2272, -5223, 120, 0, 977, -1394, 4440 },
    [680011] = { 7938, 0, 2282, -5177, 120, 0, 1602, 217, 7860 },
    [680076] = { 4278, 0, 2281, -5186, 120, 0, -698, -4679, 4200 },
    [690048] = { 4779, 1, 7567, -2174, 120, 1, 5149, -276, 4680 },
    [690053] = { 4331, 1, 7588, -2112, 120, 1, 6742, -4601, 4260 },
    [700021] = { 3041, 0, -7619, -2212, 120, 0, -6620, -2278, 2940 },
    [700056] = { 6444, 0, -7573, -2261, 120, 0, -10428, -3339, 6360 },
    [700075] = { 2206, 0, -7588, -2113, 120, 0, -6646, -1046, 2100 },
    [703203] = { 4144, 0, -7603, -2127, 120, 0, -7985, -4782, 4080 },
    [710002] = { 4570, 0, -8261, -2791, 120, 0, -8889, 437, 4500 },
    [710005] = { 1903, 0, -8265, -2806, 120, 0, -9423, -2333, 1800 },
    [710045] = { 6450, 0, -8272, -2804, 120, 0, -11186, -3389, 6360 },
    [710074] = { 3141, 0, -8270, -2805, 120, 0, -6631, -1162, 3060 },
    [713276] = { 3985, 0, -8265, -2806, 120, 0, -9048, -4892, 3900 },
    [720040] = { 7315, 1, -6891, 759, 120, 1, -7005, -3698, 7200 },
    [720042] = { 3945, 1, -6902, 803, 120, 1, -4369, 278, 3840 },
    [720079] = { 2933, 1, -6899, 757, 120, 1, -6226, -1131, 2820 },
    [730039] = { 5742, 1, -6746, 662, 120, 1, -7173, -3649, 5640 },
    [730041] = { 5324, 1, -6740, 660, 120, 1, -4285, 3393, 5220 },
    [730079] = { 2778, 1, -6728, 658, 120, 1, -6191, -1134, 2700 },
    [740006] = { 2835, 0, -6660, -1125, 120, 0, -4750, -1148, 2760 },
    [740071] = { 2908, 0, -6672, -1161, 120, 0, -8296, -2791, 2820 },
    [750021] = { 2128, 0, -6657, -1047, 120, 0, -6630, -2268, 2040 },
    [750070] = { 2345, 0, -6667, -1073, 120, 0, -7555, -2147, 2280 },
    [760011] = { 8684, 0, -544, -4789, 120, 0, 1618, 224, 8580 },
    [760013] = { 4825, 0, -531, -4776, 120, 0, -78, -895, 4740 },
    [760017] = { 2820, 0, -527, -4719, 120, 0, -1032, -3493, 2700 },
    [760068] = { 4193, 0, -522, -4751, 120, 0, 2209, -5318, 4080 },
    [770022] = { 3487, 1, -2295, -1810, 120, 1, -1131, 15, 3420 },
    [770025] = { 2407, 1, -2269, -1917, 120, 1, -412, -2543, 2340 },
    [770030] = { 3797, 1, -2296, -1806, 120, 1, -5364, -2358, 3720 },
    [780024] = { 1387, 0, 3133, -3433, 120, 0, 3027, -3588, 1320 },
    [790039] = { 3114, 1, -6231, -1131, 120, 1, -7170, -3634, 3000 },
    [790040] = { 3419, 1, -6229, -1138, 120, 1, -7137, -3831, 3300 },
    [790072] = { 3044, 1, -6232, -1131, 120, 1, -6892, 774, 2940 },
    [790073] = { 2862, 1, -6235, -1132, 120, 1, -6757, 672, 2760 },
    [800025] = { 2073, 1, -811, -3847, 120, 1, -424, -2516, 1980 },
    [800032] = { 3157, 1, -899, -3879, 120, 1, -3734, -4493, 3060 },
    [800064] = { 3984, 1, -856, -3882, 120, 1, 2677, -3817, 3900 },
    [840085] = { 1485, 0, 3109, -3084, 120, 0, 3082, -4173, 1380 },
    [840086] = { 1902, 0, 3074, -3149, 120, 0, 2519, -4638, 1800 },
    [840087] = { 1545, 0, 3004, -3165, 120, 0, 1947, -3650, 1440 },
    [5593242] = { 1871, 1, 5190, -3291, 120, 1, 4344, -2801, 1800 },
    [29132913] = { 1209, 1, -5300, -2320, 120, 1, -4623, -1557, 1140 },
    [29142914] = { 1241, 1, -4656, -1597, 120, 1, -5339, -2354, 1140 },
    [29302930] = { 10958, 1, -1287, 103, 120, 1, 7414, -2173, 10860 },
    [32030017] = { 9922, 0, -7839, -4702, 120, 0, -992, -3514, 9840 },
    [32030021] = { 3630, 0, -7837, -4702, 120, 0, -6618, -2267, 3540 },
    [32030056] = { 4659, 0, -7837, -4702, 120, 0, -10425, -3355, 4560 },
    [32030070] = { 4022, 0, -7837, -4702, 120, 0, -7564, -2203, 3960 },
    [32420052] = { 3746, 1, 4476, -2914, 120, 1, 6721, -4755, 3660 },
    [32420053] = { 3970, 1, 4456, -2927, 120, 1, 6750, -4595, 3900 },
    [32420559] = { 1853, 1, 4470, -2912, 120, 1, 5361, -3381, 1740 },
    [32603260] = { 72 },
    [32613261] = { 2851, 1, -4482, -893, 120, 1, -5256, -2769, 2760 },
    [32623262] = { 2646, 1, -5201, -2652, 120, 1, -4431, -770, 2580 },
    [32753276] = { 1636, 0, -8188, -5709, 120, 0, -9053, -4884, 1560 },
    [32760005] = { 3950, 0, -9047, -4728, 120, 0, -9385, -2137, 3840 },
    [32760008] = { 5245, 0, -9004, -4805, 120, 0, -5419, -3012, 5160 },
    [32760071] = { 3719, 0, -9048, -4728, 120, 0, -8264, -2799, 3600 },
    [32763275] = { 2048, 0, -9014, -4781, 120, 0, -8117, -5606, 1980 },
}

local function Read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and Suite.IsReadable(value) then return value end
end

local function Positive(value)
    return Suite.IsReadable(value) and type(value) == "number" and value > 0 and value < math.huge
end

local function Name(value)
    return Suite.IsReadable(value) and type(value) == "string" and #value > 0 and #value <= 256
        and not value:find("[|%c]")
end

local function Speed()
    local config = Read(C_Traits and C_Traits.GetConfigIDByTreeID, 1188)
    local node = Positive(config) and Read(C_Traits.GetNodeInfo, config, 110300)
    -- Frequent Flier increases flight path speed by 20%.
    if type(node) == "table" and Positive(node.activeRank) then return 30.4 * 1.2 end
    return 30.4
end

local function Plan(legs, speed)
    local duration, checks = 0, {}
    for _, leg in ipairs(legs) do
        local path = paths[leg.key]
        for i = 2, #path, 4 do
            checks[#checks + 1] = { world = path[i], x = path[i+1], y = path[i+2],
                time = duration + path[i+3] / speed }
        end
        duration = duration + path[1] / speed
        leg.duration = duration
    end
    return { legs = legs, speed = speed, checks = checks, destination = legs[#legs], selected = GetTime() }
end

local function Itinerary(slot)
    if not Positive(slot) then return end
    local count, map = Read(GetNumRoutes, slot), Read(GetTaxiMapID)
    if not Positive(count) or count > 100 or count % 1 ~= 0 or not Positive(map) then return end
    local nodes = Read(C_TaxiMap and C_TaxiMap.GetAllTaxiNodes, map)
    if type(nodes) ~= "table" then return end
    local bySlot = {}
    for _, node in ipairs(nodes) do
        if Suite.IsReadable(node) and type(node) == "table" and Positive(node.slotIndex)
            and Positive(node.nodeID) and node.nodeID < 10000 then
            bySlot[node.slotIndex] = node
        end
    end
    local legs, previous = {}, nil
    for index = 1, count do
        local from = Read(TaxiGetNodeSlot, slot, index, true)
        local to = Read(TaxiGetNodeSlot, slot, index, false)
        if not bySlot[from] or not bySlot[to] or (previous and previous ~= from) then return end
        local key = bySlot[from].nodeID * 10000 + bySlot[to].nodeID
        if not paths[key] then return end
        local label = bySlot[to].name
        if not Name(label) then label = Read(TaxiNodeName, to) end
        legs[index] = { key = key, name = Name(label) and label:match("^[^,]+") or "Flight path" }
        previous = to
    end
    if previous ~= slot then return end
    return Plan(legs, Speed())
end

local function Clear()
    Flight.active = nil
    Flight.unknownSince = nil
    Flight.sample, Flight.estimate = nil, nil
    if WoWForeverSuiteCharDB then WoWForeverSuiteCharDB.activeFlight = nil end
end

local function Save(trip)
    if not WoWForeverSuiteCharDB then return end
    WoWForeverSuiteCharDB.activeFlight = { started = trip.started, legs = trip.legs, speed = trip.speed,
        early = trip.early }
end

-- GetTime continues across UI reloads. Only resume while actually on a taxi.
function Flight:Restore(saved)
    self.saved = nil
    if not Suite.IsReadable(saved) or type(saved) ~= "table" or not Positive(saved.started)
        or not Positive(saved.speed) or saved.speed < 20 or saved.speed > 50
        or not Suite.IsReadable(saved.legs) or type(saved.legs) ~= "table" then return end
    local legs = {}
    for i, leg in ipairs(saved.legs) do
        if i > 100 or not Suite.IsReadable(leg) or type(leg) ~= "table" or not Positive(leg.key)
            or not paths[leg.key] or not Name(leg.name) then return end
        legs[i] = { key = leg.key, name = leg.name }
    end
    if #legs == 0 then return end
    self.saved = Plan(legs, saved.speed)
    self.saved.started = saved.started
    self.saved.early = Suite.IsReadable(saved.early) and saved.early == true
end

function Flight:Resume()
    local saved = self.saved
    self.saved = nil
    if not self.enabled or not saved or self.active or self.booking then return end
    local age = GetTime() - saved.started
    if age >= 0 and age <= saved.destination.duration + 30 then
        local airborne = Read(UnitOnTaxi, "player")
        if airborne == false then Clear(); return end
        -- Keep a pending route across another reload if the client is still loading.
        if airborne == true then self.active = saved else self.booking = saved end
        Save(saved)
    end
end

-- Correct accumulated timing error near connections without needing continuous
-- position data. Ignore distant or ambiguous matches and missing coordinates.
local function Align(trip, now)
    if not UnitPosition then return end
    local elapsed = now - trip.started
    for i = (trip.passed or 0) + 1, #trip.checks do
        local point = trip.checks[i]
        if point.time > trip.destination.duration or point.time > elapsed + 20 then return end
        if point.time >= elapsed - 20 then
            local ok, x, y, _, world = pcall(UnitPosition, "player")
            if not ok or not Suite.IsReadable(world) or not Suite.IsReadable(x) or not Suite.IsReadable(y)
                or type(x) ~= "number" or type(y) ~= "number" then return end
            if world == point.world and (x - point.x)^2 + (y - point.y)^2 <= 12^2 then
                trip.passed = i
                trip.started = now - point.time
                Save(trip)
                return
            end
        end
    end
end

local function EarlyLanding()
    if not Flight.enabled then Flight.booking = nil; return end
    local trip = Flight.active
    if not trip or trip.early or not Read(UnitOnTaxi, "player") then return end
    local now = GetTime()
    trip.started = trip.started or now
    Align(trip, now)
    local elapsed = now - trip.started
    for i, leg in ipairs(trip.legs) do
        if leg.duration > elapsed or i == #trip.legs then
            trip.destination, trip.early = leg, true
            for j = #trip.legs, i + 1, -1 do trip.legs[j] = nil end
            Save(trip)
            Suite.BoatTimer:Poll()
            return
        end
    end
end

local function RememberBooking(trip)
    Flight.booking = trip
    if not trip then return end
    if not Flight.landing then
        Flight.landing = CreateFrame("Frame")
        Flight.landing:SetScript("OnEvent", function(frame)
            if Read(UnitOnTaxi, "player") == false then
                Flight.booking = nil
                frame:UnregisterAllEvents()
            end
        end)
    end
    Flight.landing:RegisterEvent("PLAYER_CONTROL_GAINED")
end

function Flight:Configure(enabled)
    self.enabled = enabled
    if not enabled then
        if self.active then RememberBooking(self.active) end
        self.saved = nil
        Clear()
    end
    if self.hooked or not hooksecurefunc or type(TakeTaxiNode) ~= "function" then return end
    -- Both native flight map pins and legacy taxi buttons use this function.
    hooksecurefunc("TakeTaxiNode", function(slot)
        -- The taxi map closes at takeoff. Keep just the booking in memory
        -- for late opt-in, with no polling or SavedVariables writes while off.
        local trip = Itinerary(slot)
        if not self.enabled or not Suite.BoatTimer.bar then RememberBooking(trip); return end
        Clear()
        self.active, self.booking = trip, nil
        Suite.BoatTimer:Poll()
    end)
    if type(TaxiRequestEarlyLanding) == "function" then
        hooksecurefunc("TaxiRequestEarlyLanding", EarlyLanding)
    end
    self.hooked = true
end

-- Project onto nearby route segments. Two samples must agree on direction,
-- speed and the next stop before we show a time without a booked itinerary.
local function Matches(x, y, world)
    local found = {}
    local cells = Suite.FlightCells[world]
    local cell = cells and cells[math.floor(x / 256) * 1000 + math.floor(y / 256)]
    if not cell then return found end
    local strips, best, previous = Suite.FlightStrips[world]
    for _, entry in ipairs(cell) do
        local line, i = strips[math.floor(entry / 10000)], entry % 10000
        if previous ~= line then previous, best = line, 16^2 end
        local dx, dy = line[i+3] - line[i], line[i+4] - line[i+1]
        local u, v = x - line[i], y - line[i+1]
        local length = dx*dx + dy*dy
        if length > 0 then
            local t = math.min(1, math.max(0, (u*dx + v*dy) / length))
            local distance = (u - t*dx)^2 + (v - t*dy)^2
            if distance < best then
                best = distance
                found[line[1]] = line[i+2] + t*(line[i+5] - line[i+2])
            end
        end
    end
    return found
end

-- Flight strips can cross worlds. Index only the strip that ends at the
-- full leg length, never the end of a partial strip at a world boundary.
local landings
local function Landing(key)
    if not landings then
        landings = {}
        for world, strips in pairs(Suite.FlightStrips) do
            for _, line in ipairs(strips) do
                local path = paths[line[1]]
                -- Strip samples and the distance catalog round independently.
                if path and math.abs(line[#line] - path[1]) <= 1 then
                    landings[line[1]] = { world = world, x = line[#line-2], y = line[#line-1] }
                end
            end
        end
    end
    return landings[key]
end

function Flight:StopDistance(bar)
    if self.distanceTicker then self.distanceTicker:Cancel(); self.distanceTicker = nil end
    self.landingPoint, self.lastYards = nil, nil
    bar:ShowYards(false)
end

local function DirectYards(point)
    if not point or not UnitPosition then return end
    local ok, x, y, _, world = pcall(UnitPosition, "player")
    if not ok or not Suite.IsReadable(world) or world ~= point.world
        or not Suite.IsReadable(x) or not Suite.IsReadable(y)
        or type(x) ~= "number" or type(y) ~= "number" then return end
    local distance = math.sqrt((x - point.x)^2 + (y - point.y)^2)
    if distance < math.huge then return math.floor(distance + 0.5) end
end

-- Only the orange label needs a fast refresh. Keep taxi status, flight
-- matching, checkpoint correction and the landing clock on their own cadence.
local function UpdateYards(bar)
    local yards = DirectYards(Flight.landingPoint)
    if yards == Flight.lastYards then return end
    Flight.lastYards = yards
    if yards then bar.distance:SetText(yards .. " yd") end
    bar:ShowYards(yards ~= nil)
end

local function Countdown(bar, title, remaining, duration, key)
    local seconds = math.ceil(remaining)
    bar:SetTravelLayout(true, title)
    if remaining > 0 then
        local point = Landing(key)
        if point ~= Flight.landingPoint or not Flight.distanceTicker then
            Flight:StopDistance(bar)
            Flight.landingPoint = point
            if point then
                UpdateYards(bar)
                if C_Timer.NewTicker then
                    Flight.distanceTicker = C_Timer.NewTicker(0.1, function() UpdateYards(bar) end)
                end
            end
        end
        bar.time:SetText(string.format("%d:%02d", math.floor(seconds / 60), seconds % 60))
    else
        Flight:StopDistance(bar)
        bar.time:SetText("Landing soon")
    end
    bar:SetProgress(remaining, duration)
end

function Flight:EstimateLeg(bar, now)
    local last = self.sample
    if not last or now - last.time >= 2 then
        local ok, x, y, _, world = pcall(UnitPosition, "player")
        local matches = {}
        if ok and Suite.IsReadable(x) and Suite.IsReadable(y) and Suite.IsReadable(world)
            and type(x) == "number" and type(y) == "number" and type(world) == "number" then
            matches = Matches(x, y, world)
        end
        self.sample = { time = now, matches = matches }
        if last and now - last.time <= 5 then
            local candidate
            for key, yards in pairs(matches) do
                local previous = last.matches[key]
                local rate = previous and (yards - previous) / (now - last.time)
                if rate and rate >= 20 and rate <= 46 and paths[key] then
                    if candidate then candidate = nil; break end
                    candidate = key
                end
            end
            if candidate then
                local speed = Speed()
                self.estimate = { time = now, key = candidate, duration = paths[candidate][1] / speed,
                    remaining = (paths[candidate][1] - matches[candidate]) / speed }
            end
        end
    end
    local estimate = self.estimate
    local remaining = estimate and estimate.remaining - (now - estimate.time)
    if remaining and remaining > 0 and now - estimate.time <= 6 then
        Countdown(bar, "Next stop", remaining, estimate.duration, estimate.key)
    else
        bar:SetTravelLayout(true, "Flight in progress")
        self:StopDistance(bar)
        bar.time:SetText("ETA unknown")
        bar.fill:Hide()
    end
    bar:Show()
    return true
end

function Flight:Display(bar)
    if not self.enabled then return false end
    local trip = self.active
    local now = GetTime()
    local airborne = Read(UnitOnTaxi, "player")
    if type(airborne) ~= "boolean" then
        if trip or self.booking or self.sample then
            self.unknownSince = self.unknownSince or now
            -- Pause the bar without treating an unreadable result as landing.
            -- After five seconds wait for the next transport event.
            return false, now - self.unknownSince < 5
        end
        return false
    end
    self.unknownSince = nil
    if not airborne then
        if self.booking and self.booking.started then Clear() end
        self.booking, self.sample, self.estimate = nil, nil, nil
        if trip and (trip.started or now - trip.selected >= 5) then Clear() end
        return false
    end
    if not trip and self.booking then
        local booked = self.booking
        self.booking = nil
        local start = booked.started or booked.selected
        local grace = booked.started and 30 or 10
        if now >= start and now - start <= booked.destination.duration + grace then
            trip, self.active, booked.started = booked, booked, start
            Save(trip)
        elseif booked.started then
            Clear()
        end
    end
    if not trip then return self:EstimateLeg(bar, now) end
    if not trip.started then
        trip.started = now
        Save(trip)
    end
    Align(trip, now)
    local duration = trip.destination.duration
    local name = trip.destination.name
    local title = name == "Flight path" and name or "Arrive at " .. name
    Countdown(bar, title, duration - (now - trip.started), duration, trip.destination.key)
    bar:Show()
    return true
end

--[[
MIT License

Copyright (c) 2026 Wyveryx

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
]]
