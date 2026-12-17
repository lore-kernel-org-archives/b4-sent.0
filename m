From: =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
Date: Thu, 17 Dec 2026 13:24:43 +0100
Subject: [PATCH] media: av7110: rename ChangePIDs() to av7110_change_pids()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261217-kernel-fix-av7110-change-pids-v1-1-b64b374ed186@gmail.com>
X-B4-Tracking: v=1; b=H4sIAIrUI2sC/y3MQQqDMBBA0avIrB3IRDHSqxQXmozt1JJKRqUg3
 r2x7fLB5++gnIQVLsUOiTdRecUMKgvw9z7eGCVkgzW2IUsOJ06RnzjKG/vNERn8d7MExbai2hk
 fKhoc5MecOJff/7X7WdfhwX45p3AcH0hws5OBAAAA
X-Change-ID: 20261217-kernel-fix-av7110-change-pids-831470cd31b7
To: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-media@vger.kernel.org, linux-staging@lists.linux.dev, 
 =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797510286; l=3803;
 i=thedirtypanda001@gmail.com; h=from:subject:message-id;
 bh=f7nIhg5pqQkK97oYAsJYHGXYWtWFYVvGyCDOyB3kWTE=;
 b=CiLiWpQpKxHcK/K+w62dIECJ1nlPGsIGYViS8DXvP6X/eqenY+e4VUMvweTey274cDRIA6M7A
 N2Nn179fzFfB7wqEFu68QY9+/jpcMaCD9N1Ygw8OU2yiMj6wrQnaPJ5
X-Developer-Key: i=thedirtypanda001@gmail.com; a=ed25519;
 pk=r3RWSQDcZ1ZPSZzOZaryoWMxxfJPBDViV6zfaRNeO6Q=
X-Endpoint-Received: by B4 Relay for thedirtypanda001@gmail.com/default with auth_id=1840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Rename ChangePIDs() to av7110_change_pids() to follow the kernel
coding style and avoid CamelCase warnings reported by checkpatch.pl.

Signed-off-by: Jessica Höck <thedirtypanda001@gmail.com>
---
 drivers/staging/media/av7110/av7110.c    | 10 +++++-----
 drivers/staging/media/av7110/av7110.h    |  4 ++--
 drivers/staging/media/av7110/av7110_av.c |  8 ++++----
 3 files changed, 11 insertions(+), 11 deletions(-)

diff --git a/drivers/staging/media/av7110/av7110.c b/drivers/staging/media/av7110/av7110.c
index 432404eceaea..d302bb36f071 100644
--- a/drivers/staging/media/av7110/av7110.c
+++ b/drivers/staging/media/av7110/av7110.c
@@ -712,8 +712,8 @@ static inline int SetPIDs(struct av7110 *av7110, u16 vpid, u16 apid, u16 ttpid,
 			     pcrpid, vpid, apid, ttpid, subpid, aflags);
 }
 
-int ChangePIDs(struct av7110 *av7110, u16 vpid, u16 apid, u16 ttpid,
-	       u16 subpid, u16 pcrpid)
+int av7110_change_pids(struct av7110 *av7110, u16 vpid, u16 apid, u16 ttpid,
+		       u16 subpid, u16 pcrpid)
 {
 	int ret = 0;
 
@@ -850,13 +850,13 @@ static int dvb_feed_start_pid(struct dvb_demux_feed *dvbdmxfeed)
 	npids[i] = (pid[i] & 0x8000) ? 0 : pid[i];
 	if ((i == 2) && npids[i] && (dvbdmxfeed->ts_type & TS_PACKET)) {
 		npids[i] = 0;
-		ret = ChangePIDs(av7110, npids[1], npids[0], npids[2], npids[3], npids[4]);
+		ret = av7110_change_pids(av7110, npids[1], npids[0], npids[2], npids[3], npids[4]);
 		if (!ret)
 			ret = StartHWFilter(dvbdmxfeed->filter);
 		return ret;
 	}
 	if (dvbdmxfeed->pes_type <= 2 || dvbdmxfeed->pes_type == 4) {
-		ret = ChangePIDs(av7110, npids[1], npids[0], npids[2], npids[3], npids[4]);
+		ret = av7110_change_pids(av7110, npids[1], npids[0], npids[2], npids[3], npids[4]);
 		if (ret)
 			return ret;
 	}
@@ -919,7 +919,7 @@ static int dvb_feed_stop_pid(struct dvb_demux_feed *dvbdmxfeed)
 		break;
 	}
 	if (!ret)
-		ret = ChangePIDs(av7110, npids[1], npids[0], npids[2], npids[3], npids[4]);
+		ret = av7110_change_pids(av7110, npids[1], npids[0], npids[2], npids[3], npids[4]);
 	return ret;
 }
 
diff --git a/drivers/staging/media/av7110/av7110.h b/drivers/staging/media/av7110/av7110.h
index 797dda437cbe..713c2641916e 100644
--- a/drivers/staging/media/av7110/av7110.h
+++ b/drivers/staging/media/av7110/av7110.h
@@ -286,8 +286,8 @@ struct av7110 {
 	int (*fe_set_frontend)(struct dvb_frontend *fe);
 };
 
-int ChangePIDs(struct av7110 *av7110, u16 vpid, u16 apid, u16 ttpid,
-	       u16 subpid, u16 pcrpid);
+int av7110_change_pids(struct av7110 *av7110, u16 vpid, u16 apid, u16 ttpid,
+		       u16 subpid, u16 pcrpid);
 
 void av7110_ir_handler(struct av7110 *av7110, u32 ircom);
 int av7110_set_ir_config(struct av7110 *av7110);
diff --git a/drivers/staging/media/av7110/av7110_av.c b/drivers/staging/media/av7110/av7110_av.c
index 22f1335d371b..906f7e1cf4a8 100644
--- a/drivers/staging/media/av7110/av7110_av.c
+++ b/drivers/staging/media/av7110/av7110_av.c
@@ -349,10 +349,10 @@ int av7110_set_vidmode(struct av7110 *av7110, enum av7110_video_mode mode)
 			    AV7110_LOAD_VID_CODE, 1, mode);
 
 	if (!ret && !av7110->playing) {
-		ret = ChangePIDs(av7110, av7110->pids[DMX_PES_VIDEO],
-				 av7110->pids[DMX_PES_AUDIO],
-			   av7110->pids[DMX_PES_TELETEXT],
-			   0, av7110->pids[DMX_PES_PCR]);
+		ret = av7110_change_pids(av7110, av7110->pids[DMX_PES_VIDEO],
+					 av7110->pids[DMX_PES_AUDIO],
+					 av7110->pids[DMX_PES_TELETEXT], 0,
+					 av7110->pids[DMX_PES_PCR]);
 		if (!ret)
 			ret = av7110_fw_cmd(av7110, COMTYPE_PIDFILTER,
 					    AV7110_SCAN, 0);

---
base-commit: 75ac49dbd67ae4054bc6e9ec7174b1fa9f0372b2
change-id: 20261217-kernel-fix-av7110-change-pids-831470cd31b7

Best regards,
--  
Jessica Höck <thedirtypanda001@gmail.com>

