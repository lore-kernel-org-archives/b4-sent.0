From: Lewis Lakerink <lewis@retsim.com>
Subject: [PATCH 0/3] ASoC: codecs: rt5682s: Fix the codec after the card is
 rebound
Date: Fri, 01 Jan 2027 15:14:55 +1100
Message-Id: <20270101-upstream-rt5682s-card-rebind-v1-0-795f0f015a4a@retsim.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMzQrCMAwA4FcZORto6/yprzI8dGnUCNaRdCKMv
 btVj9/lW8BYhQ1O3QLKLzF5lga/6YBuqVwZJTdDcOHgvPM4T1aV0wO17vbHYEhJMyqPUjJyjH2
 kbch9ImjFpHyR968fzn/bPN6Z6veEdf0Aamvom4AAAAA=
X-Change-ID: 20270101-upstream-rt5682s-card-rebind-e9949c32d4ac
To: Oder Chiou <oder_chiou@realtek.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Derek Fang <derek.fang@realtek.com>, linux-sound@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Lewis Lakerink <lewis@retsim.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798776907; l=3031;
 i=lewis@retsim.com; s=default; h=from:subject:message-id;
 bh=Xj1jih5cUzkdq5vr8yjkJYlXMY9onrkIwUninHcY7j4=;
 b=UgqADoAf7HGmKbLiItLLy7AcSl7J+kafzl1DTgE9IDGlqJPEGYEfsh7WsoYc8IKygWM3jxiTz
 vBLa3RTY+uCDKsORWWsQAwSe5CdxrqG5JBkQ6w5f+9lN+QWXF0bEyiN
X-Developer-Key: i=lewis@retsim.com; a=ed25519;
 pk=CexlkDNYh7/WrDMRbcGAlwteGmxj/CqQNuMsW1iGNOs=
X-Endpoint-Received: by B4 Relay for lewis@retsim.com/default with auth_id=2048
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi all,

I ran into this on a Lenovo Chromebook Plus 14 (MT8196) while unloading
and loading the sound card driver. The card didn't come back, because
the codec driver registers its DAI clocks on each bind but doesn't
unregister them when the card goes away. After I unloaded the codec
driver too, reading clk_summary crashed the kernel. Patch 1 fixes both.

With that fixed the card binds again, but the codec has lost some of its
setup, since it's reset when the card goes away. On my laptop the
headphone jack was then reported as plugged in with nothing in it. Patch
2 fixes that.

Patch 3 isn't related to rebinding. It's a NULL dereference I noticed in
the calibration code while looking at the other two.

rt5668 and rt5659 had a problem like the one in patch 2, and were fixed
in November by syncing the register cache when a card binds. I tried
that first and it fixed the jack detection, but it can't restore the
volatile registers in the patch list, so I went with not resetting the
codec. I'm happy to change it if you'd rather have them all work the
same way.

To test patch 2 I unbound and bound the card, and compared the codec's
registers before and after with the cache bypassed. This is how many of
its 366 registers changed:

                                  nothing      headphones
                                  plugged in   plugged in
  patch 1                         40           47
  patch 1 and a cache sync        2            5
  all three patches               0            3

The 3 that still changed with all three patches were SAR_IL_CMD_2,
SAR_IL_CMD_4 and SAR_IL_CMD_10. They only changed by one, and the first
two also changed between two reads without rebinding the card.

There's no device tree for this laptop in mainline yet, so all of this
was on v7.4 with the cabochon/linux rauru-7.3 patches and some local
ones. The clk_summary and calibration crashes were both with the plain
v7.4 version of the codec driver. On the sound tree I've only compile
tested the series.

From reading the code, rt5682 looks like it has the problems that
patches 2 and 3 fix. I don't have one to test on, so I've left it alone.

I used an AI coding assistant to find the bugs, write the patches and
the test scripts, and draft the commit messages and this cover letter
(see Documentation/process/generated-content.rst). I've reviewed it all
myself.

Signed-off-by: Lewis Lakerink <lewis@retsim.com>
---
Lewis Lakerink (3):
      ASoC: codecs: rt5682s: Register the DAI clocks in the i2c probe
      ASoC: codecs: rt5682s: Don't reset the codec when the card goes away
      ASoC: codecs: rt5682s: Fix a NULL dereference if calibration fails

 sound/soc/codecs/rt5682s.c | 38 +++++++++++++++++++++++++-------------
 1 file changed, 25 insertions(+), 13 deletions(-)
---
base-commit: d496a20e49f7b4fe3c376e9364d70e107600b9a4
change-id: 20270101-upstream-rt5682s-card-rebind-e9949c32d4ac

Best regards,
--  
Lewis Lakerink <lewis@retsim.com>

