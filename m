From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:07 +0530
Subject: [PATCH 2/2] media: i2c: hi846: Support a 24 MHz input clock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-hi846-v1-2-77c9ee8d1cca@yahoo.com>
References: <20261213-aries-hi846-v1-0-77c9ee8d1cca@yahoo.com>
In-Reply-To: <20261213-aries-hi846-v1-0-77c9ee8d1cca@yahoo.com>
To: Martin Kepplinger-Novakovic <martink@posteo.de>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>, 
 Martin Kepplinger <martin.kepplinger@puri.sm>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150785; l=26285;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=3ric1az6XKr4IlQFMjsJ1EIXG1gjc0xgV6/gsvGgvaw=;
 b=91WGspwESPZ6jwXmyld7IQbZPC2DeFtDeBaqGlK9KT/EupqtjIzZvyP9PGmpTjQDtY7rUM3hk
 jHK7aPrs871B3W3Z5pna+pN1jyMkVuJ/RJKEzWbU4tYiWO7v8BLDOPl
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver only supports a 25 MHz input clock, but boards such as the
OnePlus Pad feed the Hi-846 with 24 MHz. Add the register settings of
the vendor for 24 MHz, with a full resolution mode over four lanes at
360 MHz. With these settings, the streaming mode register is written as
16 bits.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/media/i2c/hi846-24mhz.h | 623 ++++++++++++++++++++++++++++++++++++++++
 drivers/media/i2c/hi846.c       | 151 +++++++---
 2 files changed, 730 insertions(+), 44 deletions(-)

diff --git a/drivers/media/i2c/hi846-24mhz.h b/drivers/media/i2c/hi846-24mhz.h
new file mode 100644
index 000000000000..03a5bb8468aa
--- /dev/null
+++ b/drivers/media/i2c/hi846-24mhz.h
@@ -0,0 +1,623 @@
+/* SPDX-License-Identifier: GPL-2.0-only */
+/*
+ * HI846 24 MHz, four-lane register tables from the OnePlus Pad vendor driver.
+ * Copyright (c) 2019 MediaTek Inc.
+ */
+
+#ifndef __HI846_24MHZ_H__
+#define __HI846_24MHZ_H__
+
+static const struct hi846_reg hi846_init_24mhz[] = {
+	{ 0x0066, 0x0101 },
+	{ 0x2000, 0x98e8 },
+	{ 0x2002, 0x00ff },
+	{ 0x2004, 0x0006 },
+	{ 0x2008, 0x3fff },
+	{ 0x200a, 0xc314 },
+	{ 0x2022, 0x4130 },
+	{ 0x2034, 0x1292 },
+	{ 0x2036, 0xc02e },
+	{ 0x2038, 0x4130 },
+	{ 0x206e, 0xf0b2 },
+	{ 0x2070, 0xffbf },
+	{ 0x2072, 0x2004 },
+	{ 0x2074, 0x43c2 },
+	{ 0x2076, 0x82fa },
+	{ 0x2078, 0x12b0 },
+	{ 0x207a, 0xcab0 },
+	{ 0x207c, 0x42a2 },
+	{ 0x207e, 0x7324 },
+	{ 0x2080, 0x4130 },
+	{ 0x2082, 0x120b },
+	{ 0x2084, 0x425b },
+	{ 0x2086, 0x008c },
+	{ 0x2088, 0x4292 },
+	{ 0x208a, 0x7300 },
+	{ 0x208c, 0x82f2 },
+	{ 0x208e, 0x4292 },
+	{ 0x2090, 0x7302 },
+	{ 0x2092, 0x82f4 },
+	{ 0x2094, 0x1292 },
+	{ 0x2096, 0xc006 },
+	{ 0x2098, 0x421f },
+	{ 0x209a, 0x0710 },
+	{ 0x209c, 0x523f },
+	{ 0x209e, 0x4f82 },
+	{ 0x20a0, 0x82e4 },
+	{ 0x20a2, 0x93c2 },
+	{ 0x20a4, 0x829f },
+	{ 0x20a6, 0x241e },
+	{ 0x20a8, 0x403e },
+	{ 0x20aa, 0xfffe },
+	{ 0x20ac, 0x40b2 },
+	{ 0x20ae, 0xec78 },
+	{ 0x20b0, 0x82ec },
+	{ 0x20b2, 0x40b2 },
+	{ 0x20b4, 0xec78 },
+	{ 0x20b6, 0x82ee },
+	{ 0x20b8, 0x40b2 },
+	{ 0x20ba, 0xec78 },
+	{ 0x20bc, 0x82f0 },
+	{ 0x20be, 0x934b },
+	{ 0x20c0, 0x2405 },
+	{ 0x20c2, 0x4e0f },
+	{ 0x20c4, 0x503f },
+	{ 0x20c6, 0xffd8 },
+	{ 0x20c8, 0x4f82 },
+	{ 0x20ca, 0x82ec },
+	{ 0x20cc, 0x907b },
+	{ 0x20ce, 0x0003 },
+	{ 0x20d0, 0x200b },
+	{ 0x20d2, 0x421f },
+	{ 0x20d4, 0x82ec },
+	{ 0x20d6, 0x5e0f },
+	{ 0x20d8, 0x4f82 },
+	{ 0x20da, 0x82ee },
+	{ 0x20dc, 0x5e0f },
+	{ 0x20de, 0x4f82 },
+	{ 0x20e0, 0x82f0 },
+	{ 0x20e2, 0x3c02 },
+	{ 0x20e4, 0x432e },
+	{ 0x20e6, 0x3fe2 },
+	{ 0x20e8, 0x413b },
+	{ 0x20ea, 0x4130 },
+	{ 0x20ec, 0x421f },
+	{ 0x20ee, 0x7100 },
+	{ 0x20f0, 0x4f0e },
+	{ 0x20f2, 0x503e },
+	{ 0x20f4, 0xffd8 },
+	{ 0x20f6, 0x4e82 },
+	{ 0x20f8, 0x7a04 },
+	{ 0x20fa, 0x421e },
+	{ 0x20fc, 0x82ec },
+	{ 0x20fe, 0x5f0e },
+	{ 0x2100, 0x4e82 },
+	{ 0x2102, 0x7a06 },
+	{ 0x2104, 0x0b00 },
+	{ 0x2106, 0x7304 },
+	{ 0x2108, 0x0050 },
+	{ 0x210a, 0x40b2 },
+	{ 0x210c, 0xd081 },
+	{ 0x210e, 0x0b88 },
+	{ 0x2110, 0x421e },
+	{ 0x2112, 0x82ee },
+	{ 0x2114, 0x5f0e },
+	{ 0x2116, 0x4e82 },
+	{ 0x2118, 0x7a0e },
+	{ 0x211a, 0x521f },
+	{ 0x211c, 0x82f0 },
+	{ 0x211e, 0x4f82 },
+	{ 0x2120, 0x7a10 },
+	{ 0x2122, 0x0b00 },
+	{ 0x2124, 0x7304 },
+	{ 0x2126, 0x007a },
+	{ 0x2128, 0x40b2 },
+	{ 0x212a, 0x0081 },
+	{ 0x212c, 0x0b88 },
+	{ 0x212e, 0x4392 },
+	{ 0x2130, 0x7a0a },
+	{ 0x2132, 0x0800 },
+	{ 0x2134, 0x7a0c },
+	{ 0x2136, 0x0b00 },
+	{ 0x2138, 0x7304 },
+	{ 0x213a, 0x022b },
+	{ 0x213c, 0x40b2 },
+	{ 0x213e, 0xd081 },
+	{ 0x2140, 0x0b88 },
+	{ 0x2142, 0x0b00 },
+	{ 0x2144, 0x7304 },
+	{ 0x2146, 0x0255 },
+	{ 0x2148, 0x40b2 },
+	{ 0x214a, 0x0081 },
+	{ 0x214c, 0x0b88 },
+	{ 0x214e, 0x9382 },
+	{ 0x2150, 0x7112 },
+	{ 0x2152, 0x2402 },
+	{ 0x2154, 0x4392 },
+	{ 0x2156, 0x760e },
+	{ 0x2158, 0x4130 },
+	{ 0x215a, 0x120b },
+	{ 0x215c, 0x120a },
+	{ 0x215e, 0x4e0a },
+	{ 0x2160, 0x4f0b },
+	{ 0x2162, 0x4c0e },
+	{ 0x2164, 0x4d0f },
+	{ 0x2166, 0x8a0e },
+	{ 0x2168, 0x7b0f },
+	{ 0x216a, 0x2c02 },
+	{ 0x216c, 0x4a0c },
+	{ 0x216e, 0x4b0d },
+	{ 0x2170, 0x4c0e },
+	{ 0x2172, 0x4d0f },
+	{ 0x2174, 0x413a },
+	{ 0x2176, 0x413b },
+	{ 0x2178, 0x4130 },
+	{ 0x217a, 0x120b },
+	{ 0x217c, 0x120a },
+	{ 0x217e, 0x1209 },
+	{ 0x2180, 0x1208 },
+	{ 0x2182, 0x1207 },
+	{ 0x2184, 0x1206 },
+	{ 0x2186, 0x1205 },
+	{ 0x2188, 0x42d2 },
+	{ 0x218a, 0x82fa },
+	{ 0x218c, 0x82a0 },
+	{ 0x218e, 0x403b },
+	{ 0x2190, 0x00c1 },
+	{ 0x2192, 0x4b6f },
+	{ 0x2194, 0x4fc2 },
+	{ 0x2196, 0x82d4 },
+	{ 0x2198, 0x43c2 },
+	{ 0x219a, 0x82d5 },
+	{ 0x219c, 0x1292 },
+	{ 0x219e, 0xc046 },
+	{ 0x21a0, 0x4292 },
+	{ 0x21a2, 0x7560 },
+	{ 0x21a4, 0x82f6 },
+	{ 0x21a6, 0x4292 },
+	{ 0x21a8, 0x7562 },
+	{ 0x21aa, 0x82f8 },
+	{ 0x21ac, 0x93cb },
+	{ 0x21ae, 0x0000 },
+	{ 0x21b0, 0x2452 },
+	{ 0x21b2, 0x4215 },
+	{ 0x21b4, 0x7316 },
+	{ 0x21b6, 0x4216 },
+	{ 0x21b8, 0x7318 },
+	{ 0x21ba, 0x421f },
+	{ 0x21bc, 0x0710 },
+	{ 0x21be, 0x4f0e },
+	{ 0x21c0, 0x430f },
+	{ 0x21c2, 0x4507 },
+	{ 0x21c4, 0x4608 },
+	{ 0x21c6, 0x8e07 },
+	{ 0x21c8, 0x7f08 },
+	{ 0x21ca, 0x421f },
+	{ 0x21cc, 0x82e2 },
+	{ 0x21ce, 0x522f },
+	{ 0x21d0, 0x4f09 },
+	{ 0x21d2, 0x430a },
+	{ 0x21d4, 0x470d },
+	{ 0x21d6, 0x480e },
+	{ 0x21d8, 0x490b },
+	{ 0x21da, 0x4a0c },
+	{ 0x21dc, 0x870b },
+	{ 0x21de, 0x780c },
+	{ 0x21e0, 0x2c02 },
+	{ 0x21e2, 0x490d },
+	{ 0x21e4, 0x4a0e },
+	{ 0x21e6, 0x4d0f },
+	{ 0x21e8, 0x43d2 },
+	{ 0x21ea, 0x01b3 },
+	{ 0x21ec, 0x4d82 },
+	{ 0x21ee, 0x7324 },
+	{ 0x21f0, 0x4292 },
+	{ 0x21f2, 0x7540 },
+	{ 0x21f4, 0x82e8 },
+	{ 0x21f6, 0x4292 },
+	{ 0x21f8, 0x7542 },
+	{ 0x21fa, 0x82ea },
+	{ 0x21fc, 0x434b },
+	{ 0x21fe, 0x823f },
+	{ 0x2200, 0x4f0c },
+	{ 0x2202, 0x430d },
+	{ 0x2204, 0x421e },
+	{ 0x2206, 0x82e8 },
+	{ 0x2208, 0x421f },
+	{ 0x220a, 0x82ea },
+	{ 0x220c, 0x5e0c },
+	{ 0x220e, 0x6f0d },
+	{ 0x2210, 0x870c },
+	{ 0x2212, 0x780d },
+	{ 0x2214, 0x2801 },
+	{ 0x2216, 0x435b },
+	{ 0x2218, 0x4bc2 },
+	{ 0x221a, 0x82fa },
+	{ 0x221c, 0x93c2 },
+	{ 0x221e, 0x829a },
+	{ 0x2220, 0x201a },
+	{ 0x2222, 0x93c2 },
+	{ 0x2224, 0x82a0 },
+	{ 0x2226, 0x2404 },
+	{ 0x2228, 0x43b2 },
+	{ 0x222a, 0x7540 },
+	{ 0x222c, 0x43b2 },
+	{ 0x222e, 0x7542 },
+	{ 0x2230, 0x93c2 },
+	{ 0x2232, 0x82fa },
+	{ 0x2234, 0x2410 },
+	{ 0x2236, 0x503e },
+	{ 0x2238, 0x0003 },
+	{ 0x223a, 0x630f },
+	{ 0x223c, 0x4e82 },
+	{ 0x223e, 0x82e8 },
+	{ 0x2240, 0x4f82 },
+	{ 0x2242, 0x82ea },
+	{ 0x2244, 0x450c },
+	{ 0x2246, 0x460d },
+	{ 0x2248, 0x8e0c },
+	{ 0x224a, 0x7f0d },
+	{ 0x224c, 0x2c04 },
+	{ 0x224e, 0x4582 },
+	{ 0x2250, 0x82e8 },
+	{ 0x2252, 0x4682 },
+	{ 0x2254, 0x82ea },
+	{ 0x2256, 0x4135 },
+	{ 0x2258, 0x4136 },
+	{ 0x225a, 0x4137 },
+	{ 0x225c, 0x4138 },
+	{ 0x225e, 0x4139 },
+	{ 0x2260, 0x413a },
+	{ 0x2262, 0x413b },
+	{ 0x2264, 0x4130 },
+	{ 0x2266, 0x403e },
+	{ 0x2268, 0x00c2 },
+	{ 0x226a, 0x421f },
+	{ 0x226c, 0x7314 },
+	{ 0x226e, 0xf07f },
+	{ 0x2270, 0x000c },
+	{ 0x2272, 0x5f4f },
+	{ 0x2274, 0x5f4f },
+	{ 0x2276, 0xdfce },
+	{ 0x2278, 0x0000 },
+	{ 0x227a, 0xf0fe },
+	{ 0x227c, 0x000f },
+	{ 0x227e, 0x0000 },
+	{ 0x2280, 0x4130 },
+	{ 0x2282, 0x120b },
+	{ 0x2284, 0x120a },
+	{ 0x2286, 0x1209 },
+	{ 0x2288, 0x1208 },
+	{ 0x228a, 0x1207 },
+	{ 0x228c, 0x1206 },
+	{ 0x228e, 0x93c2 },
+	{ 0x2290, 0x00c1 },
+	{ 0x2292, 0x249f },
+	{ 0x2294, 0x425e },
+	{ 0x2296, 0x00c2 },
+	{ 0x2298, 0xc35e },
+	{ 0x229a, 0x425f },
+	{ 0x229c, 0x82a0 },
+	{ 0x229e, 0xdf4e },
+	{ 0x22a0, 0x4ec2 },
+	{ 0x22a2, 0x00c2 },
+	{ 0x22a4, 0x934f },
+	{ 0x22a6, 0x248f },
+	{ 0x22a8, 0x4217 },
+	{ 0x22aa, 0x7316 },
+	{ 0x22ac, 0x4218 },
+	{ 0x22ae, 0x7318 },
+	{ 0x22b0, 0x4326 },
+	{ 0x22b2, 0xb3e2 },
+	{ 0x22b4, 0x00c2 },
+	{ 0x22b6, 0x2482 },
+	{ 0x22b8, 0x0900 },
+	{ 0x22ba, 0x731c },
+	{ 0x22bc, 0x0800 },
+	{ 0x22be, 0x731c },
+	{ 0x22c0, 0x421a },
+	{ 0x22c2, 0x7300 },
+	{ 0x22c4, 0x421b },
+	{ 0x22c6, 0x7302 },
+	{ 0x22c8, 0x421f },
+	{ 0x22ca, 0x7304 },
+	{ 0x22cc, 0x9f82 },
+	{ 0x22ce, 0x829c },
+	{ 0x22d0, 0x2c02 },
+	{ 0x22d2, 0x531a },
+	{ 0x22d4, 0x630b },
+	{ 0x22d6, 0x4a0e },
+	{ 0x22d8, 0x4b0f },
+	{ 0x22da, 0x821e },
+	{ 0x22dc, 0x82f2 },
+	{ 0x22de, 0x721f },
+	{ 0x22e0, 0x82f4 },
+	{ 0x22e2, 0x2c68 },
+	{ 0x22e4, 0x4a09 },
+	{ 0x22e6, 0x9339 },
+	{ 0x22e8, 0x3460 },
+	{ 0x22ea, 0x0b00 },
+	{ 0x22ec, 0x7304 },
+	{ 0x22ee, 0x0320 },
+	{ 0x22f0, 0x421e },
+	{ 0x22f2, 0x7300 },
+	{ 0x22f4, 0x421f },
+	{ 0x22f6, 0x7302 },
+	{ 0x22f8, 0x531e },
+	{ 0x22fa, 0x630f },
+	{ 0x22fc, 0x4e0c },
+	{ 0x22fe, 0x4f0d },
+	{ 0x2300, 0x821c },
+	{ 0x2302, 0x82f6 },
+	{ 0x2304, 0x721d },
+	{ 0x2306, 0x82f8 },
+	{ 0x2308, 0x2c0e },
+	{ 0x230a, 0x93b2 },
+	{ 0x230c, 0x7560 },
+	{ 0x230e, 0x2003 },
+	{ 0x2310, 0x93b2 },
+	{ 0x2312, 0x7562 },
+	{ 0x2314, 0x2408 },
+	{ 0x2316, 0x4e82 },
+	{ 0x2318, 0x7540 },
+	{ 0x231a, 0x4f82 },
+	{ 0x231c, 0x7542 },
+	{ 0x231e, 0x4e82 },
+	{ 0x2320, 0x82f6 },
+	{ 0x2322, 0x4f82 },
+	{ 0x2324, 0x82f8 },
+	{ 0x2326, 0x4e82 },
+	{ 0x2328, 0x7316 },
+	{ 0x232a, 0x12b0 },
+	{ 0x232c, 0xfe66 },
+	{ 0x232e, 0x0900 },
+	{ 0x2330, 0x730e },
+	{ 0x2332, 0x403f },
+	{ 0x2334, 0x7316 },
+	{ 0x2336, 0x4a09 },
+	{ 0x2338, 0x8f29 },
+	{ 0x233a, 0x478f },
+	{ 0x233c, 0x0000 },
+	{ 0x233e, 0x460c },
+	{ 0x2340, 0x430d },
+	{ 0x2342, 0x421e },
+	{ 0x2344, 0x7300 },
+	{ 0x2346, 0x421f },
+	{ 0x2348, 0x7302 },
+	{ 0x234a, 0x9c0e },
+	{ 0x234c, 0x23f8 },
+	{ 0x234e, 0x9d0f },
+	{ 0x2350, 0x23f6 },
+	{ 0x2352, 0x0b00 },
+	{ 0x2354, 0x7304 },
+	{ 0x2356, 0x01f4 },
+	{ 0x2358, 0x5036 },
+	{ 0x235a, 0x0006 },
+	{ 0x235c, 0x460c },
+	{ 0x235e, 0x430d },
+	{ 0x2360, 0x490e },
+	{ 0x2362, 0x4e0f },
+	{ 0x2364, 0x5f0f },
+	{ 0x2366, 0x7f0f },
+	{ 0x2368, 0xe33f },
+	{ 0x236a, 0x521e },
+	{ 0x236c, 0x82e8 },
+	{ 0x236e, 0x621f },
+	{ 0x2370, 0x82ea },
+	{ 0x2372, 0x12b0 },
+	{ 0x2374, 0xfd5a },
+	{ 0x2376, 0x4e82 },
+	{ 0x2378, 0x7540 },
+	{ 0x237a, 0x4f82 },
+	{ 0x237c, 0x7542 },
+	{ 0x237e, 0x403b },
+	{ 0x2380, 0x7316 },
+	{ 0x2382, 0x421c },
+	{ 0x2384, 0x82e4 },
+	{ 0x2386, 0x430d },
+	{ 0x2388, 0x4b2f },
+	{ 0x238a, 0x590f },
+	{ 0x238c, 0x4f0e },
+	{ 0x238e, 0x430f },
+	{ 0x2390, 0x12b0 },
+	{ 0x2392, 0xfd5a },
+	{ 0x2394, 0x4e8b },
+	{ 0x2396, 0x0000 },
+	{ 0x2398, 0x4ba2 },
+	{ 0x239a, 0x82ce },
+	{ 0x239c, 0x4382 },
+	{ 0x239e, 0x82d0 },
+	{ 0x23a0, 0x12b0 },
+	{ 0x23a2, 0xfe66 },
+	{ 0x23a4, 0xd3d2 },
+	{ 0x23a6, 0x00c2 },
+	{ 0x23a8, 0x3c16 },
+	{ 0x23aa, 0x9329 },
+	{ 0x23ac, 0x3bc8 },
+	{ 0x23ae, 0x4906 },
+	{ 0x23b0, 0x5326 },
+	{ 0x23b2, 0x3fc5 },
+	{ 0x23b4, 0x4a09 },
+	{ 0x23b6, 0x8219 },
+	{ 0x23b8, 0x82ce },
+	{ 0x23ba, 0x3f95 },
+	{ 0x23bc, 0x0800 },
+	{ 0x23be, 0x731c },
+	{ 0x23c0, 0x0900 },
+	{ 0x23c2, 0x731c },
+	{ 0x23c4, 0x3f7d },
+	{ 0x23c6, 0x0900 },
+	{ 0x23c8, 0x730c },
+	{ 0x23ca, 0x0b00 },
+	{ 0x23cc, 0x7304 },
+	{ 0x23ce, 0x01f4 },
+	{ 0x23d0, 0x3fe9 },
+	{ 0x23d2, 0x0900 },
+	{ 0x23d4, 0x732c },
+	{ 0x23d6, 0x425f },
+	{ 0x23d8, 0x0788 },
+	{ 0x23da, 0x4136 },
+	{ 0x23dc, 0x4137 },
+	{ 0x23de, 0x4138 },
+	{ 0x23e0, 0x4139 },
+	{ 0x23e2, 0x413a },
+	{ 0x23e4, 0x413b },
+	{ 0x23e6, 0x4130 },
+	{ 0x23fe, 0xc056 },
+	{ 0x3236, 0xfc22 },
+	{ 0x323a, 0xfcec },
+	{ 0x323c, 0xfc82 },
+	{ 0x323e, 0xfd7a },
+	{ 0x3246, 0xfe82 },
+	{ 0x3248, 0xfc34 },
+	{ 0x324e, 0xfc6e },
+	{ 0x326a, 0xc374 },
+	{ 0x326c, 0xc37c },
+	{ 0x326e, 0x0000 },
+	{ 0x3270, 0xc378 },
+	{ 0x32e2, 0x0020 },
+	{ 0x0a00, 0x0000 },
+	{ 0x0e04, 0x0012 },
+	{ 0x002e, 0x1111 },
+	{ 0x0032, 0x1111 },
+	{ 0x0022, 0x0008 },
+	{ 0x0026, 0x0040 },
+	{ 0x0028, 0x0017 },
+	{ 0x002c, 0x09cf },
+	{ 0x005c, 0x2101 },
+	{ 0x0006, 0x09de },
+	{ 0x0008, 0x0ed8 },
+	{ 0x000e, 0x0100 },
+	{ 0x000c, 0x0022 },
+	{ 0x0a22, 0x0000 },
+	{ 0x0a24, 0x0000 },
+	{ 0x0804, 0x0000 },
+	{ 0x0a12, 0x0cc0 },
+	{ 0x0a14, 0x0990 },
+	{ 0x0710, 0x09b0 },
+	{ 0x0074, 0x09d8 },
+	{ 0x0076, 0x0000 },
+	{ 0x051e, 0x0000 },
+	{ 0x0200, 0x0400 },
+	{ 0x0a1a, 0x0c00 },
+	{ 0x0a0c, 0x0010 },
+	{ 0x0a1e, 0x0ccf },
+	{ 0x0402, 0x0110 },
+	{ 0x0404, 0x00f4 },
+	{ 0x0408, 0x0000 },
+	{ 0x0410, 0x008d },
+	{ 0x0412, 0x011a },
+	{ 0x0414, 0x864c },
+	{ 0x021c, 0x0001 },
+	{ 0x0c00, 0x9950 },
+	{ 0x0c06, 0x0021 },
+	{ 0x0c10, 0x0040 },
+	{ 0x0c12, 0x0040 },
+	{ 0x0c14, 0x0040 },
+	{ 0x0c16, 0x0040 },
+	{ 0x0a02, 0x0100 },
+	{ 0x0a04, 0x014a },
+	{ 0x0418, 0x0000 },
+	{ 0x0128, 0x0028 },
+	{ 0x012a, 0xffff },
+	{ 0x0120, 0x0046 },
+	{ 0x0122, 0x0376 },
+	{ 0x012c, 0x0020 },
+	{ 0x012e, 0xffff },
+	{ 0x0124, 0x0040 },
+	{ 0x0126, 0x0378 },
+	{ 0x0746, 0x0050 },
+	{ 0x0748, 0x01d5 },
+	{ 0x074a, 0x022b },
+	{ 0x074c, 0x03b0 },
+	{ 0x0756, 0x043f },
+	{ 0x0758, 0x3f1d },
+	{ 0x0b02, 0xe04d },
+	{ 0x0b10, 0x6821 },
+	{ 0x0b12, 0x0120 },
+	{ 0x0b14, 0x0001 },
+	{ 0x2008, 0x38fd },
+	{ 0x326e, 0x0000 },
+	{ 0x0900, 0x0300 },
+	{ 0x0902, 0xc319 },
+	{ 0x0914, 0xc109 },
+	{ 0x0916, 0x061a },
+	{ 0x0918, 0x0407 },
+	{ 0x091a, 0x0a0b },
+	{ 0x091c, 0x0e08 },
+	{ 0x091e, 0x0a00 },
+	{ 0x090c, 0x0427 },
+	{ 0x090e, 0x0059 },
+	{ 0x0954, 0x0089 },
+	{ 0x0956, 0x0000 },
+	{ 0x0958, 0x8880 },
+	{ 0x095a, 0x861e },
+	{ 0x0040, 0x0200 },
+	{ 0x0042, 0x0100 },
+	{ 0x0d04, 0x0000 },
+	{ 0x0f08, 0x2f04 },
+	{ 0x0f30, 0x001f },
+	{ 0x0f36, 0x001f },
+	{ 0x0f04, 0x3a00 },
+	{ 0x0f32, 0x025a },
+	{ 0x0f38, 0x025a },
+	{ 0x0f2a, 0x4124 },
+	{ 0x006a, 0x0100 },
+	{ 0x004c, 0x0100 },
+	{ 0x0044, 0x0001 },
+};
+
+static const struct hi846_reg hi846_3264x2448_24mhz[] = {
+	{ 0x002e, 0x1111 },
+	{ 0x0032, 0x1111 },
+	{ 0x0026, 0x0040 },
+	{ 0x002c, 0x09cf },
+	{ 0x005c, 0x2101 },
+	{ 0x0006, 0x09de },
+	{ 0x0008, 0x0ed8 },
+	{ 0x000c, 0x0022 },
+	{ 0x0a22, 0x0000 },
+	{ 0x0a24, 0x0000 },
+	{ 0x0804, 0x0000 },
+	{ 0x0a12, 0x0cc0 },
+	{ 0x0a14, 0x0990 },
+	{ 0x0074, 0x09d8 },
+	{ 0x021c, 0x0001 },
+	{ 0x0a04, 0x014a },
+	{ 0x0418, 0x0000 },
+	{ 0x0128, 0x0028 },
+	{ 0x012a, 0xffff },
+	{ 0x0120, 0x0046 },
+	{ 0x0122, 0x0376 },
+	{ 0x012c, 0x0020 },
+	{ 0x012e, 0xffff },
+	{ 0x0124, 0x0040 },
+	{ 0x0126, 0x0378 },
+	{ 0x0b02, 0xe04d },
+	{ 0x0b10, 0x6821 },
+	{ 0x0b12, 0x0120 },
+	{ 0x0b14, 0x0001 },
+	{ 0x2008, 0x38fd },
+	{ 0x326e, 0x0000 },
+	{ 0x0710, 0x09b0 },
+	{ 0x0900, 0x0300 },
+	{ 0x0902, 0xc319 },
+	{ 0x0914, 0xc109 },
+	{ 0x0916, 0x061a },
+	{ 0x0918, 0x0407 },
+	{ 0x091a, 0x0a0b },
+	{ 0x091c, 0x0e08 },
+	{ 0x091e, 0x0a00 },
+	{ 0x090c, 0x0427 },
+	{ 0x090e, 0x0059 },
+	{ 0x0954, 0x0089 },
+	{ 0x0956, 0x0000 },
+	{ 0x0958, 0x8880 },
+	{ 0x095a, 0x861e },
+	{ 0x0f32, 0x025a },
+	{ 0x0f38, 0x025a },
+	{ 0x0f2a, 0x4124 },
+	{ 0x004c, 0x0100 },
+};
+
+#endif /* __HI846_24MHZ_H__ */
diff --git a/drivers/media/i2c/hi846.c b/drivers/media/i2c/hi846.c
index e11891ba3e98..35d3fe3da5a4 100644
--- a/drivers/media/i2c/hi846.c
+++ b/drivers/media/i2c/hi846.c
@@ -204,6 +204,8 @@ struct hi846_reg {
 	u16 val;
 };
 
+#include "hi846-24mhz.h"
+
 struct hi846_reg_list {
 	u32 num_of_regs;
 	const struct hi846_reg *regs;
@@ -1047,6 +1049,8 @@ static const s64 hi846_link_freqs[] = {
 	[FREQ_INDEX_1280] = 200000000,
 };
 
+static const s64 hi846_link_freqs_24mhz[] = { 360000000 };
+
 static const struct hi846_reg_list hi846_init_regs_list_2lane = {
 	.num_of_regs = ARRAY_SIZE(hi846_init_2lane),
 	.regs = hi846_init_2lane,
@@ -1057,6 +1061,30 @@ static const struct hi846_reg_list hi846_init_regs_list_4lane = {
 	.regs = hi846_init_4lane,
 };
 
+static const struct hi846_reg_list hi846_init_regs_list_24mhz = {
+	.num_of_regs = ARRAY_SIZE(hi846_init_24mhz),
+	.regs = hi846_init_24mhz,
+};
+
+static const struct hi846_mode supported_modes_24mhz[] = {
+	{
+		.width = 3264,
+		.height = 2448,
+		.link_freq_index = 0,
+		.fps = 30,
+		.frame_len = 2526,
+		.llp = HI846_LINE_LENGTH,
+		.reg_list_4lane = {
+			.num_of_regs = ARRAY_SIZE(hi846_3264x2448_24mhz),
+			.regs = hi846_3264x2448_24mhz,
+		},
+		.crop = {
+			.width = 3264,
+			.height = 2448,
+		},
+	},
+};
+
 static const struct hi846_mode supported_modes[] = {
 	{
 		.width = 640,
@@ -1160,6 +1188,7 @@ struct hi846 {
 	struct media_pad pad;
 	struct v4l2_ctrl_handler ctrl_handler;
 	u8 nr_lanes;
+	bool clock_24mhz;
 
 	struct v4l2_ctrl *link_freq;
 	struct v4l2_ctrl *pixel_rate;
@@ -1201,6 +1230,8 @@ static u64 hi846_get_link_freq(struct hi846 *hi846)
 {
 	u8 index = hi846_get_link_freq_index(hi846);
 
+	if (hi846->clock_24mhz)
+		return hi846_link_freqs_24mhz[index];
 	return hi846_link_freqs[index];
 }
 
@@ -1413,6 +1444,9 @@ static const struct v4l2_ctrl_ops hi846_ctrl_ops = {
 static int hi846_init_controls(struct hi846 *hi846)
 {
 	struct v4l2_ctrl_handler *ctrl_hdlr;
+	const s64 *freqs = hi846->clock_24mhz ? hi846_link_freqs_24mhz : hi846_link_freqs;
+	unsigned int num_freqs = hi846->clock_24mhz ? ARRAY_SIZE(hi846_link_freqs_24mhz) :
+						     ARRAY_SIZE(hi846_link_freqs);
 	s64 exposure_max, h_blank;
 	int ret;
 	struct i2c_client *client = v4l2_get_subdevdata(&hi846->sd);
@@ -1427,9 +1461,8 @@ static int hi846_init_controls(struct hi846 *hi846)
 
 	hi846->link_freq =
 		v4l2_ctrl_new_int_menu(ctrl_hdlr, &hi846_ctrl_ops,
-				       V4L2_CID_LINK_FREQ,
-				       ARRAY_SIZE(hi846_link_freqs) - 1,
-				       0, hi846_link_freqs);
+				       V4L2_CID_LINK_FREQ, num_freqs - 1,
+				       hi846->cur_mode->link_freq_index, freqs);
 	if (hi846->link_freq)
 		hi846->link_freq->flags |= V4L2_CTRL_FLAG_READ_ONLY;
 
@@ -1529,13 +1562,17 @@ static int hi846_set_video_mode(struct hi846 *hi846, int fps)
 static int hi846_start_streaming(struct hi846 *hi846)
 {
 	struct i2c_client *client = v4l2_get_subdevdata(&hi846->sd);
+	const struct hi846_reg_list *init;
 	int ret = 0;
 	u8 val;
 
-	if (hi846->nr_lanes == 2)
-		ret = hi846_write_reg_list(hi846, &hi846_init_regs_list_2lane);
+	if (hi846->clock_24mhz)
+		init = &hi846_init_regs_list_24mhz;
+	else if (hi846->nr_lanes == 2)
+		init = &hi846_init_regs_list_2lane;
 	else
-		ret = hi846_write_reg_list(hi846, &hi846_init_regs_list_4lane);
+		init = &hi846_init_regs_list_4lane;
+	ret = hi846_write_reg_list(hi846, init);
 	if (ret) {
 		dev_err(&client->dev, "failed to set plls: %d\n", ret);
 		return ret;
@@ -1558,7 +1595,11 @@ static int hi846_start_streaming(struct hi846 *hi846)
 		return ret;
 	}
 
-	hi846_set_video_mode(hi846, hi846->cur_mode->fps);
+	if (!hi846->clock_24mhz) {
+		ret = hi846_set_video_mode(hi846, hi846->cur_mode->fps);
+		if (ret)
+			return ret;
+	}
 
 	ret = __v4l2_ctrl_handler_setup(hi846->sd.ctrl_handler);
 	if (ret)
@@ -1578,8 +1619,10 @@ static int hi846_start_streaming(struct hi846 *hi846)
 	if (!(val & BIT(2)))
 		dev_info(&client->dev, "visible pixel width and height is 0\n");
 
-	ret = hi846_write_reg(hi846, HI846_REG_MODE_SELECT,
-			      HI846_MODE_STREAMING);
+	if (hi846->clock_24mhz)
+		hi846_write_reg_16(hi846, HI846_REG_MODE_SELECT, HI846_MODE_STREAMING << 8, &ret);
+	else
+		ret = hi846_write_reg(hi846, HI846_REG_MODE_SELECT, HI846_MODE_STREAMING);
 	if (ret) {
 		dev_err(&client->dev, "failed to start stream");
 		return ret;
@@ -1595,8 +1638,13 @@ static int hi846_start_streaming(struct hi846 *hi846)
 static void hi846_stop_streaming(struct hi846 *hi846)
 {
 	struct i2c_client *client = v4l2_get_subdevdata(&hi846->sd);
+	int ret = 0;
 
-	if (hi846_write_reg(hi846, HI846_REG_MODE_SELECT, HI846_MODE_STANDBY))
+	if (hi846->clock_24mhz)
+		hi846_write_reg_16(hi846, HI846_REG_MODE_SELECT, HI846_MODE_STANDBY, &ret);
+	else
+		ret = hi846_write_reg(hi846, HI846_REG_MODE_SELECT, HI846_MODE_STANDBY);
+	if (ret)
 		dev_err(&client->dev, "failed to stop stream");
 
 	hi846->streaming = 0;
@@ -1688,6 +1736,21 @@ static int __maybe_unused hi846_resume(struct device *dev)
 	return hi846_power_on(hi846);
 }
 
+static const struct hi846_mode *hi846_get_modes(struct hi846 *hi846,
+						unsigned int *count)
+{
+	/* The 640x480 mode only has a two-lane MIPI configuration. */
+	unsigned int first = hi846->nr_lanes == 4 ? 1 : 0;
+
+	if (hi846->clock_24mhz) {
+		*count = ARRAY_SIZE(supported_modes_24mhz);
+		return supported_modes_24mhz;
+	}
+
+	*count = ARRAY_SIZE(supported_modes) - first;
+	return &supported_modes[first];
+}
+
 static int hi846_set_format(struct v4l2_subdev *sd,
 			    const struct v4l2_subdev_client_info *ci,
 			    struct v4l2_subdev_state *sd_state,
@@ -1697,6 +1760,8 @@ static int hi846_set_format(struct v4l2_subdev *sd,
 	struct v4l2_mbus_framefmt *mf = &format->format;
 	struct i2c_client *client = v4l2_get_subdevdata(sd);
 	const struct hi846_datafmt *fmt = hi846_find_datafmt(mf->code);
+	const struct hi846_mode *modes, *mode;
+	unsigned int num_modes;
 	u32 tgt_fps;
 	s32 vblank_def, h_blank;
 
@@ -1706,25 +1771,17 @@ static int hi846_set_format(struct v4l2_subdev *sd,
 		fmt = &hi846_colour_fmts[0];
 	}
 
+	modes = hi846_get_modes(hi846, &num_modes);
+	mode = v4l2_find_nearest_size(modes, num_modes, width, height,
+				      mf->width, mf->height);
 	if (format->which == V4L2_SUBDEV_FORMAT_TRY) {
+		mf->width = mode->width;
+		mf->height = mode->height;
+		mf->field = V4L2_FIELD_NONE;
 		*v4l2_subdev_state_get_format(sd_state, format->pad) = *mf;
 		return 0;
 	}
 
-	if (hi846->nr_lanes == 2) {
-		if (!hi846->cur_mode->reg_list_2lane.num_of_regs) {
-			dev_err(&client->dev,
-				"this mode is not supported for 2 lanes\n");
-			return -EINVAL;
-		}
-	} else {
-		if (!hi846->cur_mode->reg_list_4lane.num_of_regs) {
-			dev_err(&client->dev,
-				"this mode is not supported for 4 lanes\n");
-			return -EINVAL;
-		}
-	}
-
 	mutex_lock(&hi846->mutex);
 
 	if (hi846->streaming) {
@@ -1734,10 +1791,7 @@ static int hi846_set_format(struct v4l2_subdev *sd,
 
 	hi846->fmt = fmt;
 
-	hi846->cur_mode =
-		v4l2_find_nearest_size(supported_modes,
-				       ARRAY_SIZE(supported_modes),
-				       width, height, mf->width, mf->height);
+	hi846->cur_mode = mode;
 	dev_dbg(&client->dev, "%s: found mode: %dx%d\n", __func__,
 		hi846->cur_mode->width, hi846->cur_mode->height);
 
@@ -1820,9 +1874,13 @@ static int hi846_enum_frame_size(struct v4l2_subdev *sd,
 				 struct v4l2_subdev_state *sd_state,
 				 struct v4l2_subdev_frame_size_enum *fse)
 {
+	struct hi846 *hi846 = to_hi846(sd);
 	struct i2c_client *client = v4l2_get_subdevdata(sd);
+	const struct hi846_mode *modes;
+	unsigned int num_modes;
 
-	if (fse->pad || fse->index >= ARRAY_SIZE(supported_modes))
+	modes = hi846_get_modes(hi846, &num_modes);
+	if (fse->pad || fse->index >= num_modes)
 		return -EINVAL;
 
 	if (fse->code != HI846_MEDIA_BUS_FORMAT) {
@@ -1830,10 +1888,10 @@ static int hi846_enum_frame_size(struct v4l2_subdev *sd,
 		return -EINVAL;
 	}
 
-	fse->min_width = supported_modes[fse->index].width;
-	fse->max_width = supported_modes[fse->index].width;
-	fse->min_height = supported_modes[fse->index].height;
-	fse->max_height = supported_modes[fse->index].height;
+	fse->min_width = modes[fse->index].width;
+	fse->max_width = modes[fse->index].width;
+	fse->min_height = modes[fse->index].height;
+	fse->max_height = modes[fse->index].height;
 
 	dev_dbg(&client->dev, "%s: max width: %d max height: %d\n", __func__,
 		fse->max_width, fse->max_height);
@@ -1951,8 +2009,9 @@ static int hi846_identify_module(struct hi846 *hi846)
 static s64 hi846_check_link_freqs(struct hi846 *hi846,
 				  struct v4l2_fwnode_endpoint *ep)
 {
-	const s64 *freqs = hi846_link_freqs;
-	int freqs_count = ARRAY_SIZE(hi846_link_freqs);
+	const s64 *freqs = hi846->clock_24mhz ? hi846_link_freqs_24mhz : hi846_link_freqs;
+	unsigned int freqs_count = hi846->clock_24mhz ? ARRAY_SIZE(hi846_link_freqs_24mhz) :
+						       ARRAY_SIZE(hi846_link_freqs);
 	int i, j;
 
 	for (i = 0; i < freqs_count; i++) {
@@ -1998,6 +2057,11 @@ static int hi846_parse_dt(struct hi846 *hi846, struct device *dev)
 	}
 
 	hi846->nr_lanes = bus_cfg.bus.mipi_csi2.num_data_lanes;
+	if (hi846->clock_24mhz && hi846->nr_lanes != 4) {
+		dev_err(dev, "24 MHz input requires four CSI-2 data lanes\n");
+		ret = -EINVAL;
+		goto check_hwcfg_error;
+	}
 
 	if (!bus_cfg.nr_of_link_frequencies) {
 		dev_err(dev, "link-frequency property not found in DT\n");
@@ -2040,6 +2104,7 @@ static int hi846_parse_dt(struct hi846 *hi846, struct device *dev)
 static int hi846_probe(struct i2c_client *client)
 {
 	struct hi846 *hi846;
+	unsigned int num_modes;
 	int ret;
 	int i;
 	u32 mclk_freq;
@@ -2048,13 +2113,6 @@ static int hi846_probe(struct i2c_client *client)
 	if (!hi846)
 		return -ENOMEM;
 
-	ret = hi846_parse_dt(hi846, &client->dev);
-	if (ret) {
-		dev_err(&client->dev, "failed to check HW configuration: %d",
-			ret);
-		return ret;
-	}
-
 	hi846->clock = devm_v4l2_sensor_clk_get(&client->dev, NULL);
 	if (IS_ERR(hi846->clock))
 		return dev_err_probe(&client->dev, PTR_ERR(hi846->clock),
@@ -2062,11 +2120,16 @@ static int hi846_probe(struct i2c_client *client)
 				     hi846->clock);
 
 	mclk_freq = clk_get_rate(hi846->clock);
-	if (mclk_freq != 25000000)
+	hi846->clock_24mhz = mclk_freq == 24000000;
+	if (!hi846->clock_24mhz && mclk_freq != 25000000)
 		dev_warn(&client->dev,
 			 "External clock freq should be 25000000, not %u.\n",
 			 mclk_freq);
 
+	ret = hi846_parse_dt(hi846, &client->dev);
+	if (ret)
+		return ret;
+
 	for (i = 0; i < HI846_NUM_SUPPLIES; i++)
 		hi846->supplies[i].supply = hi846_supply_names[i];
 
@@ -2088,7 +2151,7 @@ static int hi846_probe(struct i2c_client *client)
 	if (ret)
 		goto err_power_off;
 
-	hi846->cur_mode = &supported_modes[0];
+	hi846->cur_mode = hi846_get_modes(hi846, &num_modes);
 
 	ret = hi846_init_controls(hi846);
 	if (ret) {

-- 
2.56.1

