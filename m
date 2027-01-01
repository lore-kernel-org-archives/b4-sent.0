From: Lewis Lakerink <lewis@retsim.com>
Subject: [PATCH 0/2] ASoC: mediatek: mt8196: Turn off the AFE in system
 sleep
Date: Fri, 01 Jan 2027 18:20:18 +1100
Message-Id: <20270101-upstream-mt8196-afe-v1-0-77616eb9d3d5@retsim.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqDMBBA4avIrDuQaKjVqxQXMZm0U/CHTBRBv
 LvRLr/FezsIRSaBttgh0srC05ihHwW4rx0/hOyzoVRlrbTSuMySItkBh/TSzRNtIAzG18YZV/n
 GQC7nSIG3+/ru/pal/5FL1wqO4wQ9/mlbdwAAAA==
X-Change-ID: 20270101-upstream-mt8196-afe-f4d74c4c3d94
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Darren Ye <darren.ye@mediatek.com>, Cyril Chao <Cyril.Chao@mediatek.com>, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>, 
 Lewis Lakerink <lewis@retsim.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798788023; l=3512;
 i=lewis@retsim.com; s=default; h=from:subject:message-id;
 bh=fzJ9U0PbDMAcVgMlfDuAKPvY+PShd8r1z9cqA34myNs=;
 b=BAQc0h0dqAyAN/nge4h2CuWqXmLMy2hSWSP3rMoB7G89HbD9zRYUbAwos6llKNPZ8H4M4Fs7P
 EMNQvw+MyGTCi6C7tfETAnYM7bxE3MTiZGr0qz9W0za5UalPxIWu33a
X-Developer-Key: i=lewis@retsim.com; a=ed25519;
 pk=CexlkDNYh7/WrDMRbcGAlwteGmxj/CqQNuMsW1iGNOs=
X-Endpoint-Received: by B4 Relay for lewis@retsim.com/default with auth_id=2048
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi all,

On my Lenovo Chromebook Plus 14 (MT8196), the 26 MHz clock stays on for
the whole sleep if a stream is open. Patch 2 fixes that with
mtk_afe_suspend() and mtk_afe_resume(), like mt8173 and mt2701 do.
mtk_afe_resume() ignores a failed resume though, and when I forced one
on this laptop the kernel panicked, so patch 1 fixes that first.

This is how long the 26 MHz clock was off in a sleep with a stream open:

               before           after
  playback     0.0 of 28.9 s    59.7 of 59.7 s
  recording    0.0 of 29.4 s    59.4 of 59.4 s

Both streams carried on after waking, with and without the patches.

I also tried fixing it the way mt8188 was fixed in 6c97476ea8d6 ("ASoC:
mediatek: mt8188: Suspend the AFE across system sleep"), with the AFE no
longer a syscore device. That turned the clock off too, but it also
turned off the AFE's power domain, and playback stopped with an I/O
error after waking (recording was fine). That's probably because the
rate and channels for that stream are in AFE_DL_24CH_CON0. It's
volatile, so they're lost when the domain is turned off.

To test patch 1 I used a kprobe to make mt8196_afe_runtime_resume() fail
once, after a sleep with a stream open. Without the patch the kernel
panicked about 1.5 seconds after the stream was closed. With it, runtime
PM turned the AFE back on and playback carried on.

I also made the resume fail every time until the stream was gone.
Playback stopped with an I/O error, and there were still some clock
warnings from turning the APLL off, but the next stream worked.

There might still be a race in those helpers. If the AFE is on with no
stream open when the system suspends, runtime PM could suspend it a
second time before the card has resumed. I couldn't trigger that here
though, because the AFE turned off as soon as I closed a stream.

There's a pending series from Venkat Yadlapati that uses the same
helpers on mt8192 [1]. It already passes on the error from
mtk_afe_resume(), so patch 1 should be useful there too.

From reading the code, mt8189 probably has the same problem in system
sleep. I don't have one to test on, so I've left it alone.

There's no device tree for this laptop in mainline yet, so all of this
was on v7.4 with the cabochon/linux rauru-7.3 patches and some local
ones. At least one of the local ones, a clock fix, is needed for the 26
MHz clock to turn off in sleep at all. I built the sound tree's AFE
driver and common code as modules for that kernel. On the sound tree
itself I've only compile tested the series. I don't have an mt8173 or
mt2701 to test patch 1 on.

I used an AI coding assistant to find the bugs, write the patches and
the test scripts, and draft the commit messages and this cover letter
(see Documentation/process/generated-content.rst). I've reviewed it all
myself.

[1] https://patch.msgid.link/20261217-aries-audio-v3-3-d756b6ec56c3@yahoo.com

Signed-off-by: Lewis Lakerink <lewis@retsim.com>
---
Lewis Lakerink (2):
      ASoC: mediatek: common: Handle a failed resume in mtk_afe_resume()
      ASoC: mediatek: mt8196: Turn off the AFE in system sleep

 sound/soc/mediatek/common/mtk-afe-fe-dai.c | 13 +++++++++++--
 sound/soc/mediatek/mt8196/mt8196-afe-pcm.c |  2 ++
 2 files changed, 13 insertions(+), 2 deletions(-)
---
base-commit: d496a20e49f7b4fe3c376e9364d70e107600b9a4
change-id: 20270101-upstream-mt8196-afe-f4d74c4c3d94

Best regards,
--  
Lewis Lakerink <lewis@retsim.com>

