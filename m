From: Vladlen Grachev <webholt@gmail.com>
Date: Sat, 26 Dec 2026 20:53:01 +0000
Subject: [PATCH] remoteproc: qcom: Report a running remoteproc to new SSR
 notifiers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-op3t-ssr-replay-v1-1-7e0496107225@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MMQqAMAxA0atIZgO1RQevIg7FphqQWhIRRXp3i
 +Mb/n9BSZgUxuYFoYuVj1TRtQ0sm08rIYdqsMYOnbUDHtmdqCoolHf/oFkc9dE4H6KBWmWhyPd
 /nOZSPr5bCjBhAAAA
X-Change-ID: 20261226-op3t-ssr-replay-0c3e5f03adf0
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Srinivas Kandagatla <srini@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-remoteproc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Yassine Oudjana <y.oudjana@protonmail.com>, 
 Vladlen Grachev <webholt@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798318385; l=3927;
 i=webholt@gmail.com; s=20261029; h=from:subject:message-id;
 bh=42kTrrm/79ayy/QYKgzyew/kbILFn5mux6XU0ZR9Bl0=;
 b=GG/GZA8L4HFrmuNeQwwK1QD+xnfXG1RWc5B/r8MpAsM5P4YH5BQG/M17svqWxEU6pgL73IVOX
 2/sLwfVpgABAGVly81nPRp9q3sd6zYmmCiYMLeJpXXKbo6BMFk0ExoW
X-Developer-Key: i=webholt@gmail.com; a=ed25519;
 pk=8kq937AiLEx3pRQ9J+BUXm28cQqT4RyMTPY5dyb04kc=
X-Endpoint-Received: by B4 Relay for webholt@gmail.com/20261029 with auth_id=1356
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

qcom-ngd-ctrl registers an SSR notifier for the ADSP and brings up the
SLIMbus controller only on QCOM_SSR_AFTER_POWERUP. If the ADSP was
already running when the driver probed, for instance because the driver
is a module loaded later, the event has already been sent and SLIMbus
never comes up. On the OnePlus 3T this leaves the sound card waiting for
the WCD9335 codec forever.

Keep track of whether the remoteproc is running and, if it is, send
QCOM_SSR_AFTER_POWERUP to a notifier when it is registered. A lock keeps
the state and the registration in order with the events. Other events
are not replayed: the other users handle QCOM_SSR_AFTER_POWERUP only by
logging it or by waiting for it, as qcom-ngd-ctrl does.

Link: https://lore.kernel.org/all/20220510144219.806391-2-y.oudjana@protonmail.com/
Fixes: a899d324863a3 ("slimbus: qcom-ngd-ctrl: add Sub System Restart support")
Suggested-by: Yassine Oudjana <y.oudjana@protonmail.com>
Signed-off-by: Vladlen Grachev <webholt@gmail.com>
---
This is a rework of Yassine's patch from 2022 (Link above), which got no
replies. It replayed the last event of any kind, with NULL data and
without locking, so a new notifier could get QCOM_SSR_BEFORE_POWERUP for
a remoteproc that was never started, and drivers that read the data on
QCOM_SSR_BEFORE_SHUTDOWN would dereference NULL. This version replays
only QCOM_SSR_AFTER_POWERUP, with the real data, under a lock.
---
 drivers/remoteproc/qcom_common.c | 25 +++++++++++++++++++++++++
 1 file changed, 25 insertions(+)

diff --git a/drivers/remoteproc/qcom_common.c b/drivers/remoteproc/qcom_common.c
index 5294e327f158..552df1d458de 100644
--- a/drivers/remoteproc/qcom_common.c
+++ b/drivers/remoteproc/qcom_common.c
@@ -86,6 +86,9 @@ struct qcom_ssr_subsystem {
 	const char *name;
 	struct srcu_notifier_head notifier_list;
 	struct list_head list;
+	/* serializes the running state with notifier registration */
+	struct mutex lock;
+	bool running;
 };
 
 static LIST_HEAD(qcom_ssr_subsystem_list);
@@ -396,6 +399,7 @@ static struct qcom_ssr_subsystem *qcom_ssr_get_subsys(const char *name)
 	}
 	info->name = kstrdup_const(name, GFP_KERNEL);
 	srcu_init_notifier_head(&info->notifier_list);
+	mutex_init(&info->lock);
 
 	/* Add to global notification list */
 	list_add_tail(&info->list, &qcom_ssr_subsystem_list);
@@ -425,8 +429,23 @@ void *qcom_register_ssr_notifier(const char *name, struct notifier_block *nb)
 	if (IS_ERR(info))
 		return info;
 
+	mutex_lock(&info->lock);
 	srcu_notifier_chain_register(&info->notifier_list, nb);
 
+	/*
+	 * If the remoteproc is already running, the notifier has missed the
+	 * QCOM_SSR_AFTER_POWERUP event: report it now.
+	 */
+	if (info->running) {
+		struct qcom_ssr_notify_data data = {
+			.name = info->name,
+			.crashed = false,
+		};
+
+		nb->notifier_call(nb, QCOM_SSR_AFTER_POWERUP, &data);
+	}
+	mutex_unlock(&info->lock);
+
 	return &info->notifier_list;
 }
 EXPORT_SYMBOL_GPL(qcom_register_ssr_notifier);
@@ -468,8 +487,11 @@ static int ssr_notify_start(struct rproc_subdev *subdev)
 		.crashed = false,
 	};
 
+	mutex_lock(&ssr->info->lock);
+	ssr->info->running = true;
 	srcu_notifier_call_chain(&ssr->info->notifier_list,
 				 QCOM_SSR_AFTER_POWERUP, &data);
+	mutex_unlock(&ssr->info->lock);
 	return 0;
 }
 
@@ -481,8 +503,11 @@ static void ssr_notify_stop(struct rproc_subdev *subdev, bool crashed)
 		.crashed = crashed,
 	};
 
+	mutex_lock(&ssr->info->lock);
+	ssr->info->running = false;
 	srcu_notifier_call_chain(&ssr->info->notifier_list,
 				 QCOM_SSR_BEFORE_SHUTDOWN, &data);
+	mutex_unlock(&ssr->info->lock);
 }
 
 static void ssr_notify_unprepare(struct rproc_subdev *subdev)

---
base-commit: 3badde97ca403d15d9289d15fd3b731a954417a5
change-id: 20261226-op3t-ssr-replay-0c3e5f03adf0

Best regards,
-- 
Vladlen Grachev <webholt@gmail.com>

