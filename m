From: Fedor Truntsev <ftruncev@gmail.com>
Date: Sat, 02 Jan 2027 00:24:32 -0600
Subject: [PATCH] fs/fdtable: align fd_array to avoid file_lock false
 sharing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-fdtable-align-fd-array-v1-1-ed48ebf75f25@gmail.com>
X-B4-Tracking: v=1; b=H4sIAB+YOGsC/x3MwQqDMAyA4VeRnBeIVRnsVYaH2KZdQLqRylCK7
 27x+B3+v0IRUynw6iqY/LXoNzf0jw78h3MS1NAMjtyTenIYw8bLKsirptyEbMYHEoU4TsEPbvT
 Q4p9J1P0ev+fzvADhJ6F7aAAAAA==
To: viro@zeniv.linux.org.uk, jack@suse.cz, brauner@kernel.org
Cc: linux-fsdevel@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798871071; l=1808;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=DLSq36estO4ryZxyvdZ5LbD8uVYLl0HEXxY8GE3tOck=;
 b=yTrzQAdiOM683TCQszN58mD+vsGut1BvoAiQL31VWTBJ/p6yv91EOwLxYcHJrZQ2Ju9K1ax8c
 bIj1WYQUM3CBas8NfsKt2S11iT3oBjzon+F/aPb6PFIwPQsOyf1PmGb
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In struct files_struct, file_lock (____cacheline_aligned_in_smp) and the
adjacent next_fd / close_on_exec_init / open_fds_init /
full_fds_bits_init fields occupy 32 bytes. Consequently, fd_array[0..3]
on 64-byte cacheline architectures (and fd_array[0..11] on 128-byte
cacheline architectures) share the same cacheline as file_lock and
open_fds_init.

Every open(), close(), socket(), accept(), pipe(), or dup() acquires
file_lock and mutates next_fd/open_fds_init, bouncing fd_array[0..3]
out of L1/L2 of threads performing lockless fdget() on low file
descriptors.

Because struct files_struct is already L1-cacheline aligned via
file_lock and sizeof(fd_array) is 512 bytes (a multiple of both 64 and
128 bytes), adding ____cacheline_aligned_in_smp to fd_array simply
relocates existing tail padding before fd_array with 0 bytes of struct
size growth (704B -> 704B on 64B cachelines; 768B -> 768B on 128B
cachelines).

Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
fs/fdtable: align fd_array to avoid false sharing with file_lock
---
 include/linux/fdtable.h | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/include/linux/fdtable.h b/include/linux/fdtable.h
index ba2536c3b..5159f7b46 100644
--- a/include/linux/fdtable.h
+++ b/include/linux/fdtable.h
@@ -53,7 +53,7 @@ struct files_struct {
 	unsigned long close_on_exec_init[1];
 	unsigned long open_fds_init[1];
 	unsigned long full_fds_bits_init[1];
-	struct file __rcu * fd_array[NR_OPEN_DEFAULT];
+	struct file __rcu *fd_array[NR_OPEN_DEFAULT] ____cacheline_aligned_in_smp;
 };
 
 struct file_operations;

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270102-fdtable-align-fd-array-00df45dc324c

Best regards,
-- 
Fedor Truntsev <ftruncev@gmail.com>

