From: Xingjian Du <xingjian.du97@gmail.com>
Date: Sun, 27 Dec 2026 23:38:43 -0500
Subject: [PATCH 5/6] pcmcia: pxa2xx: update socket timing after every CPU
 frequency change
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-series-1-pxa27x-fixes-v1-5-a63c1416be8d@gmail.com>
References: <20261227-b4-series-1-pxa27x-fixes-v1-0-a63c1416be8d@gmail.com>
In-Reply-To: <20261227-b4-series-1-pxa27x-fixes-v1-0-a63c1416be8d@gmail.com>
To: Daniel Mack <daniel@zonque.org>, 
 Haojian Zhuang <haojian.zhuang@gmail.com>, 
 Robert Jarzmik <robert.jarzmik@free.fr>, 
 Russell King <linux@armlinux.org.uk>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 Dominik Brodowski <linux@dominikbrodowski.net>
Cc: Arnd Bergmann <arnd@kernel.org>, soc@kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-clk@vger.kernel.org, 
 linux-gpio@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xingjian Du <xingjian.du97@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798432719; l=2293;
 i=xingjian.du97@gmail.com; s=20261228; h=from:subject:message-id;
 bh=JAGU4GYlXLsp5edOE+YkpxXZskwGCgdEMi9vBVizmYw=;
 b=RmNdj4eztQ5tH0sv3wvu/DLCPEDtUa1PDi2Nvg4Zgvui1vlCsoOP/w9WRpIWepxxcr/EkJcvu
 hmEXM31pa40AfKDSyLd7o/eGwot1lqFaAlyc2RNwQRLTYtaAB+uKiQJ
X-Developer-Key: i=xingjian.du97@gmail.com; a=ed25519;
 pk=GpFy4vAWEcPF9KpjB4bG0NmCI97UaWCgbQow8i5E0gc=
X-Endpoint-Received: by B4 Relay for xingjian.du97@gmail.com/20261228 with auth_id=2024
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pxa2xx_pcmcia_frequency_change() currently updates socket timings on
CPUFREQ_PRECHANGE when speeding up and on CPUFREQ_POSTCHANGE when
slowing down.

However, pxa2xx_pcmcia_set_timing() obtains the bus clock by calling
clk_get_rate(skt->clk). During CPUFREQ_PRECHANGE, the clock transition
has not happened yet, so clk_get_rate() still returns the old, slower
frequency. That leaves the socket programmed with wait states calculated
for the old clock, making the strobes too short once the faster clock
takes effect.

Update the socket timings on CPUFREQ_POSTCHANGE for all frequency
transitions so clk_get_rate() always reports the actual post-change
memory clock rate.

Signed-off-by: Xingjian Du <xingjian.du97@gmail.com>
---
 drivers/pcmcia/pxa2xx_base.c | 29 +++++++++--------------------
 1 file changed, 9 insertions(+), 20 deletions(-)

diff --git a/drivers/pcmcia/pxa2xx_base.c b/drivers/pcmcia/pxa2xx_base.c
index 370a8e16d..eb879461e 100644
--- a/drivers/pcmcia/pxa2xx_base.c
+++ b/drivers/pcmcia/pxa2xx_base.c
@@ -179,26 +179,15 @@ pxa2xx_pcmcia_frequency_change(struct soc_pcmcia_socket *skt,
 			       unsigned long val,
 			       struct cpufreq_freqs *freqs)
 {
-	switch (val) {
-	case CPUFREQ_PRECHANGE:
-		if (freqs->new > freqs->old) {
-			debug(skt, 2, "new frequency %u.%uMHz > %u.%uMHz, "
-			       "pre-updating\n",
-			       freqs->new / 1000, (freqs->new / 100) % 10,
-			       freqs->old / 1000, (freqs->old / 100) % 10);
-			pxa2xx_pcmcia_set_timing(skt);
-		}
-		break;
-
-	case CPUFREQ_POSTCHANGE:
-		if (freqs->new < freqs->old) {
-			debug(skt, 2, "new frequency %u.%uMHz < %u.%uMHz, "
-			       "post-updating\n",
-			       freqs->new / 1000, (freqs->new / 100) % 10,
-			       freqs->old / 1000, (freqs->old / 100) % 10);
-			pxa2xx_pcmcia_set_timing(skt);
-		}
-		break;
+	/*
+	 * clk_get_rate() reports the updated memory clock only after the
+	 * transition completes; refresh PCMCIA wait states on POSTCHANGE.
+	 */
+	if (val == CPUFREQ_POSTCHANGE) {
+		debug(skt, 2, "frequency %u.%uMHz -> %u.%uMHz, updating\n",
+		      freqs->old / 1000, (freqs->old / 100) % 10,
+		      freqs->new / 1000, (freqs->new / 100) % 10);
+		pxa2xx_pcmcia_set_timing(skt);
 	}
 	return 0;
 }

-- 
2.98.0

