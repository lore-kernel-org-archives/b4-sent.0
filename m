From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Tue, 01 Dec 2026 10:08:48 +0000
Subject: [PATCH] PM / devfreq: passive: Use the parent's frequency in
 update_devfreq()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-devfreq-passive-freq0-v1-1-e5e770518abc@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw6CMBBG4Vchs2aSXgSir0JcVPirwwKxo40J4
 d0tsvwW56ykSAKlS7VSQhaV51xg64qGR5jvYBmLyRnXWusNj8gx4cVLUJUM3mG4a73z9hTOPjZ
 U2iUhyvf/7a+H9XObMLz3GW3bDwT9kvJ5AAAA
X-Change-ID: 20261130-devfreq-passive-freq0-7632314a93f5
To: MyungJoo Ham <myungjoo.ham@samsung.com>, 
 Kyungmin Park <kyungmin.park@samsung.com>, 
 Chanwoo Choi <cw00.choi@samsung.com>
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796119727; l=3797;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=uB8Rd6gISPtJ/noBGvai63w1BSGasILNPze8lHpJk18=;
 b=L2vfTQcKWvu9Kk2tBWDphXnb4u5KhMH/w8KYB1GKZac0+g9seUKgQQQpyePcRhTEm68bLZJyp
 E3dcytiViJBAB+jiJNzC8qnEbv0UD4Tv+3x1aWzEqicNGg5ZOZeCtkP
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

update_devfreq() calls the passive governor with freq 0, so a PM QoS,
sysfs min/max or OPP change on a passive device with a devfreq parent
sets it as if the parent ran at its lowest OPP.

Remember the parent's frequency from its transition notifier and use
it when freq is 0.

Fixes: 996133119f57 ("PM / devfreq: Add new passive governor")
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
KUnit, qemu arm64 (KASAN, lockdep): a QoS change keeps the child at the
parent's frequency; unpatched it drops to the lowest OPP. No hardware test.

Claude (Anthropic) wrote the code and commit message; I reviewed both.
---
 drivers/devfreq/governor_passive.c | 22 ++++++++++++++++++++--
 include/linux/devfreq.h            |  2 ++
 2 files changed, 22 insertions(+), 2 deletions(-)

diff --git a/drivers/devfreq/governor_passive.c b/drivers/devfreq/governor_passive.c
index d7feecd900f1..b0d2c788c29e 100644
--- a/drivers/devfreq/governor_passive.c
+++ b/drivers/devfreq/governor_passive.c
@@ -161,6 +161,10 @@ static int get_target_freq_with_devfreq(struct devfreq *devfreq,
 	unsigned long child_freq = ULONG_MAX;
 	int i, count;
 
+	/* update_devfreq() passes 0 */
+	if (!*freq)
+		*freq = p_data->parent_freq;
+
 	/* Get target freq via required opps */
 	child_freq = get_target_freq_by_required_opp(parent_devfreq->dev.parent,
 						parent_devfreq->opp_table,
@@ -372,11 +376,14 @@ static int devfreq_passive_notifier_call(struct notifier_block *nb,
 	mutex_lock_nested(&devfreq->lock, SINGLE_DEPTH_NESTING);
 	switch (event) {
 	case DEVFREQ_PRECHANGE:
-		if (parent->previous_freq > freq)
+		if (parent->previous_freq > freq) {
+			data->parent_freq = freq;
 			ret = devfreq_update_target(devfreq, freq);
+		}
 
 		break;
 	case DEVFREQ_POSTCHANGE:
+		data->parent_freq = freq;
 		if (parent->previous_freq < freq)
 			ret = devfreq_update_target(devfreq, freq);
 		break;
@@ -406,12 +413,23 @@ static int devfreq_passive_register_notifier(struct devfreq *devfreq)
 			= (struct devfreq_passive_data *)devfreq->data;
 	struct devfreq *parent = (struct devfreq *)p_data->parent;
 	struct notifier_block *nb = &p_data->nb;
+	int ret;
 
 	if (!parent)
 		return -EPROBE_DEFER;
 
 	nb->notifier_call = devfreq_passive_notifier_call;
-	return devfreq_register_notifier(parent, nb, DEVFREQ_TRANSITION_NOTIFIER);
+	ret = devfreq_register_notifier(parent, nb, DEVFREQ_TRANSITION_NOTIFIER);
+	if (ret)
+		return ret;
+
+	mutex_lock(&parent->lock);
+	mutex_lock_nested(&devfreq->lock, SINGLE_DEPTH_NESTING);
+	p_data->parent_freq = parent->previous_freq;
+	mutex_unlock(&devfreq->lock);
+	mutex_unlock(&parent->lock);
+
+	return 0;
 }
 
 static int devfreq_passive_event_handler(struct devfreq *devfreq,
diff --git a/include/linux/devfreq.h b/include/linux/devfreq.h
index 809ef29b9af5..df53adda9951 100644
--- a/include/linux/devfreq.h
+++ b/include/linux/devfreq.h
@@ -322,6 +322,7 @@ enum devfreq_parent_dev_type {
  * @nb:			the notifier block for DEVFREQ_TRANSITION_NOTIFIER or
  *			CPUFREQ_TRANSITION_NOTIFIER list.
  * @cpu_data_list:	the list of cpu frequency data for all cpufreq_policy.
+ * @parent_freq:	the last frequency of the parent devfreq device.
  *
  * The devfreq_passive_data have to set the devfreq instance of parent
  * device with governors except for the passive governor. But, don't need to
@@ -342,6 +343,7 @@ struct devfreq_passive_data {
 	struct devfreq *this;
 	struct notifier_block nb;
 	struct list_head cpu_data_list;
+	unsigned long parent_freq;
 };
 
 #if !defined(CONFIG_PM_DEVFREQ)

---
base-commit: e7c25197980f6edcf38a8167996eb4626a0a5c0d
change-id: 20261130-devfreq-passive-freq0-7632314a93f5

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

