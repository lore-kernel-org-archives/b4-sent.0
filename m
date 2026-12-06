From: Zack Eckersley Pallett <zackary12389@yahoo.co.uk>
Subject: [PATCH RESEND 0/2] media: mn88472: fix PER counting, add DVB-T BER
Date: Sun, 06 Dec 2026 19:39:44 +0000
Message-Id: <20261206-mn88472-stats-v1-0-e780bef4eaec@yahoo.co.uk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAC6FWsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwMz3dw8CwsTcyPd4pLEkmJdg5RE8+RU01SjJFMLJaCegqLUtMwKsHn
 RSkGuwa5+LkqxtbUAKgISb2cAAAA=
To: Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, 
 Zack Eckersley Pallett <zackary12389@yahoo.co.uk>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796586004; l=2455;
 i=zackary12389@yahoo.co.uk; s=20261206; h=from:subject:message-id;
 bh=RtWIpCLOfAmSrK4dfGXpmpgiMFojB+fGmNWnZ1OUuEM=;
 b=5ou6NqcLKqKisix4Z7POuGq1soms0GHPLBIj3/6b0H6klDNTKLNe6lyB9q8d+pzAQ2ZfiJMzN
 yR05JHfzd4bCb4j8/wAntSo7nXtERd2hayLRIhvLWk1GB+hRkNO92+U
X-Developer-Key: i=zackary12389@yahoo.co.uk; a=ed25519;
 pk=yRSeMhBHcIKS4OJ9N5oEFPFHnV/c552TaZ1tgN95lzw=
X-Endpoint-Received: by B4 Relay for zackary12389@yahoo.co.uk/20261206 with auth_id=1768
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Resend: the patches from the first posting didn't reach the list because
of a problem with my mail provider. No changes.

Two small changes to the MN88472 DVBv5 statistics, found while studying an
Xbox One Digital TV Tuner (045e:02d5: DiB0700 + MN88472 + TDA18250).

Patch 1 fixes block_error growing by 65535 per poll when the demod has
sync but has measured no packets (the PER registers read ff ff 00 00).

Patch 2 reports the DVB-T post-Viterbi bit error counter at 0x9f-0xa3 as
post_bit_error/post_bit_count, the same way mn88473 already does. Benjamin
Larsson found these registers in 2014; his patch used the DVBv3 read_ber()
callback and review asked for DVBv5 statistics.

Testing: Xbox One tuner, Ubuntu kernel 6.8 with the patched module built
out of tree, UK muxes, 10 one-second samples each. Deltas are from the
DVBv5 stats; the raw registers were read over I2C alongside.

  682 MHz DVB-T2, locked, no TS packets (PER regs ff ff 00 00):
    stock:   block_error +1245165, block_count +0 in 10 s
    patched: block counters stay FE_SCALE_NOT_AVAILABLE
  482 MHz DVB-T:  PER 0/9728, BER 0 (0/395639232)
  530 MHz DVB-T2: PER 0/9728, BER not available
  634 MHz DVB-T:  PER 9728/9728, BER 3.92e-2 (15515200/395637600),
                  equal to the BER computed from the raw 0x9f-0xa3 values

Each poll adds the most recent measurement window, and the frontend
thread polls about twice per ~0.9 s window, so the absolute counts are
roughly doubled. The ratios are unaffected. The existing PER code and
mn88473 behave the same way.

Not tested: DVB-C (not available here), and other MN88472 boards such
as the Astrometa DVB-T2 sticks. Both patches only touch code shared by
all boards.

Both patches were drafted with an AI coding assistant (Claude Code) from
register captures taken over I2C on the hardware above. I have reviewed
them and tested them as described.

Signed-off-by: Zack Eckersley Pallett <zackary12389@yahoo.co.uk>
---
Zack Eckersley Pallett (2):
      media: mn88472: ignore PER readings with no packets counted
      media: mn88472: implement DVB-T BER statistics

 drivers/media/dvb-frontends/mn88472.c | 39 +++++++++++++++++++++++++++++++----
 1 file changed, 35 insertions(+), 4 deletions(-)
---
base-commit: 55b53566aca7ffffa2b0447ffc02e6b1dabca634
change-id: 20261206-mn88472-stats-0da7ce5e2b58

Best regards,
-- 
Zack Eckersley Pallett <zackary12389@yahoo.co.uk>

