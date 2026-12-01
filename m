From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:07:03 +0400
Subject: [PATCH 4/6] ASoC: es9356: disable runtime PM in remove
 unconditionally
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-asoc-rpm-v1-4-477189293ad4@mbzuai.ac.ae>
References: <20261201-s2p-asoc-rpm-v1-0-477189293ad4@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-asoc-rpm-v1-0-477189293ad4@mbzuai.ac.ae>
To: David Rhodes <david.rhodes@cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Zhang Yi <zhangyi@everest-semi.com>, Oder Chiou <oder_chiou@realtek.com>, 
 ChiYuan Huang <cy_huang@richtek.com>, 
 Srinivas Kandagatla <srini@kernel.org>
Cc: linux-sound@vger.kernel.org, patches@opensource.cirrus.com, 
 linux-arm-msm@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152210; l=1312;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=1bjqHTeO2WmnLTLT0EiuRT9QpnH8G5khLpleTH238hY=;
 b=yBTM1E+ZZWggi74nR2eJzeF2Hq8IMGNrQRHD/rlKWvlWWcq7EPVP7wIfRMJlHe64eUzRClWbM
 j6I2rTLlNXUDCtLk2aWlYcuvdhfNLpdDI5lfuQUSaMGcDkMHt88Xzv/
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

es9356_sdca_init() enables runtime PM at probe time, before the codec
is enumerated. es9356_sdw_remove() calls pm_runtime_disable() only if
first_hw_init is set, and that flag is set in es9356_sdca_io_init()
once the codec has attached for the first time.

If the driver is unbound before the codec ever attached, runtime PM
stays enabled on the SoundWire device. The next probe calls
pm_runtime_enable() again and the PM core prints "Unbalanced
pm_runtime_enable!".

Disable runtime PM in remove unconditionally, as max98373-sdw and
rt711-sdca do.

Fixes: 5d9cb740cd38 ("ASoC: es9356-sdca: Add ES9356 SDCA driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/es9356.c | 3 +--
 1 file changed, 1 insertion(+), 2 deletions(-)

diff --git a/sound/soc/codecs/es9356.c b/sound/soc/codecs/es9356.c
index cc69336dff79..267db423b691 100644
--- a/sound/soc/codecs/es9356.c
+++ b/sound/soc/codecs/es9356.c
@@ -1150,8 +1150,7 @@ static void es9356_sdw_remove(struct sdw_slave *slave)
 		cancel_delayed_work_sync(&es9356->button_detect_work);
 	}
 
-	if (es9356->first_hw_init)
-		pm_runtime_disable(&slave->dev);
+	pm_runtime_disable(&slave->dev);
 
 	mutex_destroy(&es9356->disable_irq_lock);
 	mutex_destroy(&es9356->pde_lock);

-- 
Git-157)

