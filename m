From: Weidong Wang <weidongw@illinois.edu>
Date: Thu, 03 Dec 2026 18:59:15 -0600
Subject: [PATCH] clk: vt8500: Return the error from
 vtwm_pll_determine_rate()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-kbug-l1923-v1-1-590e67d6beaa@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAGIQEmsC/yXMTQ5AMBBA4avIrDXRaervKmJBDQZBWkQi7q5Yf
 ov3LnBkmRzkwQWWDna8zB4yDMD01dyR4MYbMMJYYqTEWO+dmGSGSmSNToxWaYpKgg9WSy2f36w
 of7u9Hshs7wHu+wF9CoOObgAAAA==
X-Change-ID: 20261203-kbug-l1923-9d57c5388231
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>
Cc: Jerome Brunet <jbrunet+clk@baylibre.com>, linux-clk@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796345954; l=1511;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=rHQQKKj/rFiG0TjBe1MTi35CeFNpZIGyFjj4am6p5Bc=;
 b=bqB/mEXT/Z8jXsELuZcFOIfCxUmGbw5jOkjos6uLNJQ2aszCegHYEJtumD9Ug/D2sk858E2LM
 /UhEQ376sn7C2FFM7biPO5QGej8Wah3fSOFZvPRXlagIZAia2zU61NI
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a *_find_pll_bits() helper rejects the requested rate,
vtwm_pll_determine_rate() stores the negative errno in the unsigned
req->rate and returns 0. The clock core then treats the request as
successful and clk_round_rate() reports a bogus rate near ULONG_MAX
instead of an error.

Return the error as the old round_rate() op did, and only set req->rate
on success.

Found by a static analysis tool.

Fixes: ff03cca71ebd ("clk: vt8500: convert from round_rate() to determine_rate()")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/clk/clk-vt8500.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/clk/clk-vt8500.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/clk/clk-vt8500.c b/drivers/clk/clk-vt8500.c
index 581ac00c31bc..4624b902f82c 100644
--- a/drivers/clk/clk-vt8500.c
+++ b/drivers/clk/clk-vt8500.c
@@ -637,9 +637,9 @@ static int vtwm_pll_determine_rate(struct clk_hw *hw,
 	}
 
 	if (ret)
-		req->rate = ret;
-	else
-		req->rate = round_rate;
+		return ret;
+
+	req->rate = round_rate;
 
 	return 0;
 }

---
base-commit: 65cf6d500df204cd5bb487773b26c9221d73a247
change-id: 20261203-kbug-l1923-9d57c5388231

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

