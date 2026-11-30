From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:56:47 +0400
Subject: [PATCH] power: supply: ab8500_chargalg: clear the workqueue
 pointer on unbind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-d94-v1-1-b3b2febd3778@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4as0s9ZEJw3hKmJBOxgLmg4iEXdXL
 L/kf+8CocgkUKsLIh0svC4JJlPgpm4ZSbNPBsyxMAYrLRi0r6x2pbEFosv94CHVIdLA5/fUtL9
 l72dy2zuH+34A4tL0w2sAAAA=
X-Change-ID: 20261129-s2p-d94-c714622c0dfd
To: Linus Walleij <linusw@kernel.org>, Sebastian Reichel <sre@kernel.org>
Cc: Sebastian Reichel <sebastian.reichel@collabora.com>, 
 linux-pm@vger.kernel.org, Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796079408; l=2125;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=9vdBP7dXERniYm21++F4oR0/Smit/1A2p3Ziep4YUBs=;
 b=oGvsgAc9rz9jvarpajP6EQKFmRIIsnKZf9DtgBDh82JCrcvBldBoFLNYIs0hYQZ5G4i5yMY1o
 qp8xrbX6pEmBLWubzCoDnovo/vDOI1adlLJqDEV3hFcBPhSjX4weyxf
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The chargalg power supply is registered in probe and stays registered
when the component is unbound, but ab8500_chargalg_unbind() destroys
chargalg_wq and leaves the pointer in place.
ab8500_chargalg_external_power_changed() checks the pointer before
queueing, so the next supply change after an unbind queues work on the
destroyed workqueue. ab8500_chargalg_resume() queues without any check.

Clear chargalg_wq after destroying it, which is the state the check
expects before the first bind, and return early from resume when there
is no workqueue. A supply change that races with unbind itself is not
covered.

Fixes: 1c1f13a006ed ("power: supply: ab8500: Move to componentized binding")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/power/supply/ab8500_chargalg.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/drivers/power/supply/ab8500_chargalg.c b/drivers/power/supply/ab8500_chargalg.c
index fba6ba90eecd..64bfd11c1dff 100644
--- a/drivers/power/supply/ab8500_chargalg.c
+++ b/drivers/power/supply/ab8500_chargalg.c
@@ -1687,6 +1687,10 @@ static int __maybe_unused ab8500_chargalg_resume(struct device *dev)
 {
 	struct ab8500_chargalg *di = dev_get_drvdata(dev);
 
+	/* Nothing to run while the component is not bound */
+	if (!di->chargalg_wq)
+		return 0;
+
 	/* Kick charger watchdog if charging (any charger online) */
 	if (di->chg_info.online_chg)
 		queue_delayed_work(di->chargalg_wq, &di->chargalg_wd_work, 0);
@@ -1759,6 +1763,7 @@ static void ab8500_chargalg_unbind(struct device *dev, struct device *master,
 
 	/* Delete the work queue */
 	destroy_workqueue(di->chargalg_wq);
+	di->chargalg_wq = NULL;
 }
 
 static const struct component_ops ab8500_chargalg_component_ops = {

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d94-c714622c0dfd

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

