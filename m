From: moongomon <moongomon@proton.me>
Date: Wed, 23 Dec 2026 03:39:37 -0800
Subject: [PATCH] tools/accounting/delaytop: keep PSI data when IRQ pressure
 is absent
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-delaytop-irq-v1-1-a2f19e6adea6@proton.me>
X-B4-Tracking: v=1; b=H4sIAPiyK2sC/yWMSw7CMAwFr1J5TaTG4SO4CmKRpC41grS1AwJVv
 TsJLOfpzSygJEwKp2YBoRcrj6mA3TQQB5+uZLgrDNji3iI609Hdf/I4GZbZ2HbnHB5pe+gdFGU
 S6vn9y50vf9ZnuFHMtVEfwSuZID7FoU4Pr5kE1vULEvx5vIkAAAA=
X-Change-ID: 20261223-delaytop-irq-1053329e47f3
To: Andrew Morton <akpm@linux-foundation.org>, 
 Wang Yaxin <wang.yaxin@zte.com.cn>, Fan Yu <fan.yu9@zte.com.cn>
Cc: Xu Xin <xu.xin@linux.dev>, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798025991; l=2760;
 i=moongomon@proton.me; s=moongomon; h=from:subject:message-id;
 bh=5KbpKa72+FmhlbzrojTBYWSGGGmkHsw8mtEQu4FN190=;
 b=Ngw8I3zJiPVkkRcxpu9H274D/a9EnxfK8Y+pqI4NIsfX8IO0ru9+uL3Y3S1rVH9gPKvCxTbUP
 GCvJKHI5DneA5XJu+6bZUk3TCFPnbwiTNQzqJtW/VoPywKXU3YN9cU6
X-Developer-Key: i=moongomon@proton.me; a=ed25519;
 pk=i7+pRzIcoe7nyAa7gS+ISDSXTIMydkvbEziZ7A9ZhlY=
X-Endpoint-Received: by B4 Relay for moongomon@proton.me/moongomon with auth_id=1976
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The kernel only creates /proc/pressure/irq with IRQ time accounting.
If that file is absent, delaytop counts an error and suggests enabling
PSI even when CPU, memory and I/O pressure are all available.

Treat ENOENT for the optional IRQ file as normal. Show the IRQ row
only after reading a valid full record in the current refresh. Keep
reporting other open and parse failures.

Tested in QEMU on Linux 6.12.117 with psi=1 and no IRQ file, and with
psi=0. Simulated IRQ input also covered valid and malformed records,
access errors and disappearance between refreshes.

OpenAI Codex helped identify and reproduce the issue, implement the
fix, run the tests and draft this description.

Fixes: 0c10f9cd812f ("tools/delaytop: improve error handling for missing PSI support")
Signed-off-by: moongomon <moongomon@proton.me>
---
 tools/accounting/delaytop.c | 20 ++++++++++++--------
 1 file changed, 12 insertions(+), 8 deletions(-)

diff --git a/tools/accounting/delaytop.c b/tools/accounting/delaytop.c
index c3ef1e30..fac5743b 100644
--- a/tools/accounting/delaytop.c
+++ b/tools/accounting/delaytop.c
@@ -109,6 +109,7 @@ struct psi_stats {
 	unsigned long long io_full_total;
 	double irq_full_avg10, irq_full_avg60, irq_full_avg300;
 	unsigned long long irq_full_total;
+	bool have_irq;
 };
 
 /* Task delay information structure */
@@ -654,7 +655,7 @@ static int read_psi_stats(void)
 		error_count++;
 	}
 
-	/* IRQ pressure (only full) */
+	/* The IRQ pressure file requires CONFIG_IRQ_TIME_ACCOUNTING. */
 	fp = fopen(PSI_IRQ_PATH, "r");
 	if (fp) {
 		while (fgets(line, sizeof(line), fp)) {
@@ -665,11 +666,13 @@ static int read_psi_stats(void)
 				if (ret != 4) {
 					fprintf(stderr, "Failed to parse IRQ full PSI data\n");
 					error_count++;
+				} else {
+					psi.have_irq = true;
 				}
 			}
 		}
 		fclose(fp);
-	} else {
+	} else if (errno != ENOENT) {
 		fprintf(stderr, "Warning: Failed to open %s\n", PSI_IRQ_PATH);
 		error_count++;
 	}
@@ -1101,12 +1104,13 @@ static void display_results(int psi_ret)
 			psi.io_some_avg60,
 			psi.io_some_avg300,
 			psi.io_some_total / 1000);
-		suc &= BOOL_FPRINT(out, PSI_LINE_FORMAT,
-			"IRQ full:",
-			psi.irq_full_avg10,
-			psi.irq_full_avg60,
-			psi.irq_full_avg300,
-			psi.irq_full_total / 1000);
+		if (psi.have_irq)
+			suc &= BOOL_FPRINT(out, PSI_LINE_FORMAT,
+					   "IRQ full:",
+					   psi.irq_full_avg10,
+					   psi.irq_full_avg60,
+					   psi.irq_full_avg300,
+					   psi.irq_full_total / 1000);
 	}
 
 	if (cfg.container_path) {

---
base-commit: 204d9a62039b78714199e4e77b03d07618af1f3e
change-id: 20261223-delaytop-irq-1053329e47f3

Best regards,
--  
moongomon <moongomon@proton.me>

