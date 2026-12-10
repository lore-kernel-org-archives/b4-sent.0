From: Devon Openheim <devopenm@proton.me>
Date: Thu, 10 Dec 2026 03:23:26 +0100
Subject: [PATCH 2/2] ASoC: cs35l35: Fix classh-bst-overide node lookup and
 duplicate read
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-cs35l35-yaml-bindings-v1-2-cbfa4f687c12@proton.me>
References: <20261210-cs35l35-yaml-bindings-v1-0-cbfa4f687c12@proton.me>
In-Reply-To: <20261210-cs35l35-yaml-bindings-v1-0-cbfa4f687c12@proton.me>
To: David Rhodes <david.rhodes@cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, patches@opensource.cirrus.com, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796869405; l=1496;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=f3LxowWdNHxqVIQXUpIefA+c+rVxsRKMOxaWDH2nrAg=;
 b=hkKp7eS8VsvydxpmYNGF3Pzdm0vjiZlb+HugSlYkN0VBoIZO/POrkczYaxTqqX7Je0oFehEN7
 Z46yVBvXE02DCwybg/H2VKnUqTt719tuzCpQifTfVXAMQTFZjZld/H4
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cs35l35_handle_of_data() reads cirrus,classh-bst-overide from
the parent device node (np) instead of the
cirrus,classh-internal-algo child node (classh) where the
binding documents it and where all other Class H properties
are read from. As a result the property is never found in
normal device trees. Read it from classh instead.

Also remove the duplicate back-to-back read of
cirrus,classh-bst-max-limit, which read and assigned the
same property twice in a row.

Fixes: 6387f866a2cc ("ASoC: Add support for Cirrus Logic CS35L35 Amplifier")
Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 sound/soc/codecs/cs35l35.c | 10 +---------
 1 file changed, 1 insertion(+), 9 deletions(-)

diff --git a/sound/soc/codecs/cs35l35.c b/sound/soc/codecs/cs35l35.c
index 33b6bca40..00e15437b 100644
--- a/sound/soc/codecs/cs35l35.c
+++ b/sound/soc/codecs/cs35l35.c
@@ -1318,15 +1318,7 @@ static int cs35l35_handle_of_data(struct i2c_client *i2c_client,
 
 	if (classh_config->classh_algo_enable) {
 		classh_config->classh_bst_override =
-			of_property_read_bool(np, "cirrus,classh-bst-overide");
-
-		ret = of_property_read_u32(classh,
-					   "cirrus,classh-bst-max-limit",
-					   &val32);
-		if (ret >= 0) {
-			val32 |= CS35L35_VALID_PDATA;
-			classh_config->classh_bst_max_limit = val32;
-		}
+			of_property_read_bool(classh, "cirrus,classh-bst-overide");
 
 		ret = of_property_read_u32(classh,
 					   "cirrus,classh-bst-max-limit",

-- 
2.56.1

