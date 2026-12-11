From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 10:28:24 +0000
Subject: [PATCH 6.1.y v2] ALSA: pcm: oss: Fix setup list UAF on proc write
 error
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261211-alsa-oss-61-v2-v2-1-3e39e622aa95@certik.com>
X-B4-Tracking: v=1; b=H4sIAEfQG2sC/1WNwQrCMBBEf6Xs2a1NhCj+injYpBsbKYlka1FK/
 71JPXmcx8ybBYRzYIFrs0DmOUhIsQR9aMANFB+MoS8ZdKeN0kohjUKYRNAonDXSmU4Xxx1776C
 MXpl9+OzCG5hWtV+4/7C87ZPdVGW1aEkYbabohoqEYz+lNGLlx/8TWNcNrYsvi6gAAAA=
X-Change-ID: 20261211-alsa-oss-61-v2-a7a38ce0effc
To: stable@vger.kernel.org
Cc: cassiogabrielcontato@gmail.com, Takashi Iwai <tiwai@suse.de>, 
 linux-sound@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796984903; l=3900;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=cO6GFazqwUwzSBJFgjKcFxWKOWXpzwy98ootc3EAkpU=;
 b=/W213b4Ddotqa4jGR4PuvEwu7uLtJqOl5WJs+dpI572t+UrMoIf6M/x7Qw68D89nQvhwQ37qy
 XW/25vnc/xcAM8ZTRsonPmGk2QDYhWyTy5vmfbCBF3UN7toFOzXxNWg
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Cássio Gabriel <cassiogabrielcontato@gmail.com>

commit 4cc54bdd54b337e77115be5b55577d1c58608eae upstream.

snd_pcm_oss_proc_write() links a newly allocated setup entry into the
OSS setup list before duplicating the task name. If the task-name
allocation fails, the error path frees the already linked entry and
leaves setup_list pointing at freed memory.

A later OSS device open can then walk the stale list entry in
snd_pcm_oss_look_for_setup() and dereference freed memory.

Allocate the task name and initialize the setup entry before publishing
the entry on setup_list. Also fetch the initial proc read iterator only
after taking setup_mutex, so all setup_list traversal follows the same
list lifetime rules.

Reported-by: syzbot+8e498074a794999eb41c@syzkaller.appspotmail.com
Closes: https://lore.kernel.org/all/6a1062b7.170a0220.35b2b7.0003.GAE@google.com
Closes: https://syzkaller.appspot.com/bug?extid=8e498074a794999eb41c
Fixes: 060d77b9c04a ("[ALSA] Fix / clean up PCM-OSS setup hooks")
Signed-off-by: Cássio Gabriel <cassiogabrielcontato@gmail.com>
Link: https://patch.msgid.link/20260522-alsa-pcm-oss-setup-uaf-v1-1-40bdcc4d17e8@gmail.com
Signed-off-by: Takashi Iwai <tiwai@suse.de>
[ adapted to 6.1.y: retain explicit setup_mutex lock and unlock ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v2:
- Sent on its own; v1 was wrongly bundled with an unrelated btrfs fix.

6.1.y takes setup_mutex with explicit mutex_lock()/mutex_unlock()
instead of guard(), so the new error path and the new continue unlock
it before leaving the iteration.

Tested on v6.1.194: x86_64 W=1 build of pcm_oss.o, base vs patched,
no new warnings; under QEMU/KVM with snd-dummy, the patched kernel
reads the OSS setup list, adds and updates entries, opens the OSS DSP
and clears the list. The kstrdup() failure path was checked in the
source, not exercised.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 sound/core/oss/pcm_oss.c | 21 +++++++++++++--------
 1 file changed, 13 insertions(+), 8 deletions(-)

diff --git a/sound/core/oss/pcm_oss.c b/sound/core/oss/pcm_oss.c
index 0d948e99b335..159b111a11f1 100644
--- a/sound/core/oss/pcm_oss.c
+++ b/sound/core/oss/pcm_oss.c
@@ -2983,8 +2983,10 @@ static void snd_pcm_oss_proc_read(struct snd_info_entry *entry,
 				  struct snd_info_buffer *buffer)
 {
 	struct snd_pcm_str *pstr = entry->private_data;
-	struct snd_pcm_oss_setup *setup = pstr->oss.setup_list;
+	struct snd_pcm_oss_setup *setup;
+
 	mutex_lock(&pstr->oss.setup_mutex);
+	setup = pstr->oss.setup_list;
 	while (setup) {
 		snd_iprintf(buffer, "%s %u %u%s%s%s%s%s%s\n",
 			    setup->task_name,
@@ -3072,6 +3074,14 @@ static void snd_pcm_oss_proc_write(struct snd_info_entry *entry,
 				mutex_unlock(&pstr->oss.setup_mutex);
 				return;
 			}
+			template.task_name = kstrdup(task_name, GFP_KERNEL);
+			if (!template.task_name) {
+				kfree(setup);
+				buffer->error = -ENOMEM;
+				mutex_unlock(&pstr->oss.setup_mutex);
+				return;
+			}
+			*setup = template;
 			if (pstr->oss.setup_list == NULL)
 				pstr->oss.setup_list = setup;
 			else {
@@ -3079,13 +3089,8 @@ static void snd_pcm_oss_proc_write(struct snd_info_entry *entry,
 				     setup1->next; setup1 = setup1->next);
 				setup1->next = setup;
 			}
-			template.task_name = kstrdup(task_name, GFP_KERNEL);
-			if (! template.task_name) {
-				kfree(setup);
-				buffer->error = -ENOMEM;
-				mutex_unlock(&pstr->oss.setup_mutex);
-				return;
-			}
+			mutex_unlock(&pstr->oss.setup_mutex);
+			continue;
 		}
 		*setup = template;
 		mutex_unlock(&pstr->oss.setup_mutex);

---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261211-alsa-oss-61-v2-a7a38ce0effc

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

