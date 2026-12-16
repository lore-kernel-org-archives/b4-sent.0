From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Thu, 17 Dec 2026 02:30:13 +0530
Subject: [PATCH v3 04/16] ALSA: memalloc: Look up the SRAM pool by the
 generic sram property
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aries-audio-v3-4-d756b6ec56c3@yahoo.com>
References: <20261217-aries-audio-v3-0-d756b6ec56c3@yahoo.com>
In-Reply-To: <20261217-aries-audio-v3-0-d756b6ec56c3@yahoo.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jiaxin Yu <jiaxin.yu@mediatek.com>, Shane Chien <shane.chien@mediatek.com>, 
 Chen-Yu Tsai <wenst@chromium.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, bui duc phuc <phucduc.bui@gmail.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>, Stephan Gerhold <stephan@gerhold.net>, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797454810; l=1109;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=fvhlFec+l+mye8PyaOo3K8y4nJ3a+6rkokea/a3voiA=;
 b=wPBuw5dopxRl4DJt8WcAgAsm4MsjKpnjgzrRUqIE+WEyFGY4kJVY8UYEW0b4QW0+/jO7pDEOA
 3qp7Axvjw/WAe/iecRooFtZTzrNdEG+0Yf3Ft/4ta8SaxDAK7S78KzL
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SRAM buffer allocator gets its pool from an "iram" property. That
was never documented as a generic property, while "sram" is the one
in the dtschema SRAM consumer binding.

Look up "sram" first and keep "iram" as a fallback, so that new
bindings can use the generic property and existing device trees still
work.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 sound/core/memalloc.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/sound/core/memalloc.c b/sound/core/memalloc.c
index 8fec4a8fd219..8eeeba123494 100644
--- a/sound/core/memalloc.c
+++ b/sound/core/memalloc.c
@@ -430,7 +430,10 @@ static void *snd_dma_iram_alloc(struct snd_dma_buffer *dmab, size_t size)
 	void *p;
 
 	if (dev->of_node) {
-		pool = of_gen_pool_get(dev->of_node, "iram", 0);
+		/* "sram" is the generic property, "iram" the older one */
+		pool = of_gen_pool_get(dev->of_node, "sram", 0);
+		if (!pool)
+			pool = of_gen_pool_get(dev->of_node, "iram", 0);
 		/* Assign the pool into private_data field */
 		dmab->private_data = pool;
 

-- 
2.56.1

