From: Nikolas Kraetzschmar <dev@nkraetzschmar.xyz>
Date: Thu, 10 Dec 2026 00:10:43 +0100
Subject: [PATCH RFC] proc: allow creation of placeholder entries
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-proc_placeholders-v1-1-ed4024f8b4e3@nkraetzschmar.xyz>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWNzQrCMBCEX6Xs2dQ2kpZ4FXwAryKSn42NlCRkt
 Qil726ihznMMPPNCoTZI8GxWSHj4snHUEy/a8BMKjyQeVs88I4PPe8kSzmae5qVwSnOFjOxYTx
 IKS1yJQSUXcro/OfHvMLlfILbP6S3fqJ5VVqtaUXIdFbBTDVaHO2L2NiKtn44gm37Ava5FpafA
 AAA
X-Change-ID: 20261209-proc_placeholders-673999de2a55
To: Christian Brauner <brauner@kernel.org>, 
 Alexander Viro <viro@zeniv.linux.org.uk>, 
 Alexey Gladkov <legion@kernel.org>, Dan Klishch <danilklishch@gmail.com>
Cc: Aleksa Sarai <aleksa@amutable.com>, 
 "Eric W. Biederman" <ebiederm@xmission.com>, 
 Alexey Dobriyan <adobriyan@gmail.com>, Kees Cook <kees@kernel.org>, 
 Jan Kara <jack@suse.cz>, linux-fsdevel@vger.kernel.org, 
 containers@lists.linux.dev, linux-api@vger.kernel.org, 
 Nikolas Kraetzschmar <dev@nkraetzschmar.xyz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796857902; l=17873;
 i=dev@nkraetzschmar.xyz; s=20261209; h=from:subject:message-id;
 bh=PyLw65vyEXTj7Li73sDpjHSfKuVdq++OWtJd2192zso=;
 b=ySs2xVbFhsPF5SNQyVCY7y2NmBGR6Z+J9PDvK74JuHcwHmeq8YImoJ36LxcHnWzvG0/SC7Tnw
 AuCcmizwcFPBc1RY/aNMiXiqJGGXPHyuqZNUDW3Xam/4fz00+4uEtrD
X-Developer-Key: i=dev@nkraetzschmar.xyz; a=ed25519;
 pk=msd7A7y3qVY38Ch6mSFheh34XKh6f37xmiJ6UXj6QkU=
X-Endpoint-Received: by B4 Relay for dev@nkraetzschmar.xyz/20261209 with auth_id=1818
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 05dab768fc2d ("proc: handle subset=pid separately in userns
visibility checks") allows mounting procfs with subset=pid even when
no fully visible procfs instance is available. While this makes it
possible to mount procfs for a new PID namespace inside an unprivileged
container, it has limited utility for nested containers because it is
missing commonly used files such as /proc/meminfo and /proc/cpuinfo.

Add a new mount option placeholders that can be used in combination with
subset=pid to allow userspace to create empty files and directories at
the root of a procfs instance to serve as mountpoints.
That way a more usable proc instances can be constructed from subset=pid
plus bind mounts for things like meminfo and cpuinfo from a different
existing proc instance.

Placeholders do not provide access to any kernel interfaces, so this
does not bypass any visibility restrictions. But it does allow constructing
a procfs for a different PID namespace while keeping selected non PID
entries that were already accessible through an existing mount.

Also allow the creation of symlinks on the procfs root to create entries
like /proc/mounts and /proc/net pointing to self/mounts and self/net.

Besides unprivileged nested containers this change could also be useful for
regular container runtimes. Instead of mounting a full proc instance and
masking individual entries runtimes could then always mount a subset=pid
instance and only make explicitly allowlisted entries available to the
container via bind mounts. New top level non PID entries introduced by
new kernel versions or created by kernel modules would then be excluded
by default without requiring updates to the container runtime or changes
to its set of masked paths.

Placeholder creation and removal require CAP_SYS_ADMIN in the user
namespace owning the procfs superblock. Placeholder files cannot be
read from or written to, and placeholder directories cannot contain
additional entries.

Use persistent dentries to represent placeholders and an XArray to
enumerate them using stable directory offsets in the range reserved
for non-PID entries.

The placeholders option requires subset=pid and cannot be changed
after mounting.

Link: https://lore.kernel.org/r/87zh9idu3h.fsf@x220.int.ebiederm.org
Link: https://lore.kernel.org/r/20251214180254.799969-1-danilklishch@gmail.com
Signed-off-by: Nikolas Kraetzschmar <dev@nkraetzschmar.xyz>
---
 Documentation/filesystems/proc.rst |  13 +-
 fs/proc/inode.c                    |   6 +
 fs/proc/internal.h                 |   1 +
 fs/proc/root.c                     | 282 ++++++++++++++++++++++++++++++++++++-
 include/linux/proc_fs.h            |   3 +
 5 files changed, 301 insertions(+), 4 deletions(-)

diff --git a/Documentation/filesystems/proc.rst b/Documentation/filesystems/proc.rst
index fa7a468e8edf..d35fbec5f0ed 100644
--- a/Documentation/filesystems/proc.rst
+++ b/Documentation/filesystems/proc.rst
@@ -2396,12 +2396,13 @@ Chapter 4: Configuring procfs
 
 The following mount options are supported:
 
-	=========	========================================================
+	============	========================================================
 	hidepid=	Set /proc/<pid>/ access mode.
 	gid=		Set the group authorized to learn processes information.
 	subset=		Show only the specified subset of procfs.
 	pidns=		Specify a the namespace used by this procfs.
-	=========	========================================================
+	placeholders	Allow creating placeholder entries.
+	============	========================================================
 
 hidepid=off or hidepid=0 means classic mode - everybody may access all
 /proc/<pid>/ directories (default).
@@ -2435,6 +2436,14 @@ are not related to tasks. This option cannot be changed on an existing
 procfs instance because overmounts that existed before the change could
 otherwise remain reachable after the top level procfs entries are hidden.
 
+placeholders allows creating empty files or directories as well as symlinks
+at the root of the procfs. These can be used to combine a subset=pid procfs
+instance with bind mounts from another procfs instance, e.g. to selectively
+make `/proc/cpuinfo` and `/proc/meminfo` available but nothing else.
+This option requires subset=pid to also be set. This option cannot be changed
+on an existing procfs instance. Creating and deleting placeholders requires
+CAP_SYS_ADMIN in the user namespace owning the procfs instance.
+
 pidns= specifies a pid namespace (either as a string path to something like
 `/proc/$pid/ns/pid`, or a file descriptor when using `FSCONFIG_SET_FD`) that
 will be used by the procfs instance when translating pids. By default, procfs
diff --git a/fs/proc/inode.c b/fs/proc/inode.c
index 02aa3e5f8c93..e0e2df04dbe6 100644
--- a/fs/proc/inode.c
+++ b/fs/proc/inode.c
@@ -63,6 +63,7 @@ static struct inode *proc_alloc_inode(struct super_block *sb)
 		return NULL;
 	ei->pid = NULL;
 	ei->fd = 0;
+	ei->placeholder = false;
 	ei->op.proc_get_link = NULL;
 	ei->pde = NULL;
 	ei->sysctl = NULL;
@@ -76,6 +77,9 @@ static void proc_free_inode(struct inode *inode)
 {
 	struct proc_inode *ei = PROC_I(inode);
 
+	if (ei->placeholder && S_ISLNK(inode->i_mode))
+		kfree(inode->i_link);
+
 	if (ei->pid)
 		put_pid(ei->pid);
 	/* Let go of any associated proc directory entry */
@@ -184,6 +188,8 @@ static int proc_show_options(struct seq_file *seq, struct dentry *root)
 		seq_printf(seq, ",hidepid=%s", hidepid2str(fs_info->hide_pid));
 	if (fs_info->pidonly != PROC_PIDONLY_OFF)
 		seq_printf(seq, ",subset=pid");
+	if (fs_info->placeholders)
+		seq_puts(seq, ",placeholders");
 
 	return 0;
 }
diff --git a/fs/proc/internal.h b/fs/proc/internal.h
index 7b9dcbc6fdec..9cced8956a8d 100644
--- a/fs/proc/internal.h
+++ b/fs/proc/internal.h
@@ -185,6 +185,7 @@ union proc_op {
 struct proc_inode {
 	struct pid *pid;
 	unsigned int fd;
+	bool placeholder;
 	union proc_op op;
 	struct proc_dir_entry *pde;
 	struct ctl_table_header *sysctl;
diff --git a/fs/proc/root.c b/fs/proc/root.c
index dfee1caa26f7..a53504423600 100644
--- a/fs/proc/root.c
+++ b/fs/proc/root.c
@@ -23,15 +23,20 @@
 #include <linux/cred.h>
 #include <linux/magic.h>
 #include <linux/slab.h>
+#include <linux/fs_dirent.h>
+#include <linux/capability.h>
 
 #include "internal.h"
 
+static const struct inode_operations proc_root_placeholder_inode_operations;
+
 struct proc_fs_context {
 	struct pid_namespace	*pid_ns;
 	unsigned int		mask;
 	enum proc_hidepid	hidepid;
 	int			gid;
 	enum proc_pidonly	pidonly;
+	bool			placeholders;
 };
 
 enum proc_param {
@@ -39,12 +44,14 @@ enum proc_param {
 	Opt_hidepid,
 	Opt_subset,
 	Opt_pidns,
+	Opt_placeholders,
 };
 
 static const struct fs_parameter_spec proc_fs_parameters[] = {
 	fsparam_u32("gid",		Opt_gid),
 	fsparam_string("hidepid",	Opt_hidepid),
 	fsparam_string("subset",	Opt_subset),
+	fsparam_flag("placeholders",	Opt_placeholders),
 	fsparam_file_or_string("pidns",	Opt_pidns),
 	{}
 };
@@ -193,6 +200,10 @@ static int proc_parse_param(struct fs_context *fc, struct fs_parameter *param)
 			return err;
 		break;
 
+	case Opt_placeholders:
+		ctx->placeholders = true;
+		break;
+
 	case Opt_pidns:
 #ifdef CONFIG_PID_NS
 		/*
@@ -234,12 +245,19 @@ static int proc_apply_options(struct proc_fs_info *fs_info,
 	    ctx->pidonly != fs_info->pidonly)
 		return invalf(fc, "proc: subset=pid cannot be changed\n");
 
+	if ((ctx->mask & (1 << Opt_placeholders)) &&
+	    fc->purpose == FS_CONTEXT_FOR_RECONFIGURE &&
+	    ctx->placeholders != fs_info->placeholders)
+		return invalf(fc, "proc: placeholders cannot be changed\n");
+
 	if (ctx->mask & (1 << Opt_gid))
 		fs_info->pid_gid = make_kgid(user_ns, ctx->gid);
 	if (ctx->mask & (1 << Opt_hidepid))
 		fs_info->hide_pid = ctx->hidepid;
 	if (ctx->mask & (1 << Opt_subset))
 		fs_info->pidonly = ctx->pidonly;
+	if (ctx->mask & (1 << Opt_placeholders))
+		fs_info->placeholders = ctx->placeholders;
 	if (ctx->mask & (1 << Opt_pidns) &&
 	    !WARN_ON_ONCE(fc->purpose == FS_CONTEXT_FOR_RECONFIGURE)) {
 		put_pid_ns(fs_info->pid_ns);
@@ -253,6 +271,8 @@ static int proc_fill_super(struct super_block *s, struct fs_context *fc)
 	struct proc_fs_context *ctx = fc->fs_private;
 	struct inode *root_inode;
 	struct proc_fs_info *fs_info;
+	kuid_t uid;
+	kgid_t gid;
 	int ret;
 
 	fs_info = kzalloc_obj(*fs_info);
@@ -265,6 +285,8 @@ static int proc_fill_super(struct super_block *s, struct fs_context *fc)
 	if (ret)
 		return ret;
 
+	xa_init_flags(&fs_info->placeholder_entries, XA_FLAGS_ALLOC);
+
 	/* User space would break if executables or devices appear on proc */
 	s->s_iflags |= SB_I_NOEXEC | SB_I_NODEV;
 	s->s_flags |= SB_NODIRATIME | SB_NOSUID | SB_NOEXEC;
@@ -295,6 +317,19 @@ static int proc_fill_super(struct super_block *s, struct fs_context *fc)
 		return -ENOMEM;
 	}
 
+	if (fs_info->placeholders) {
+		uid = make_kuid(s->s_user_ns, 0);
+		if (uid_valid(uid))
+			root_inode->i_uid = uid;
+
+		gid = make_kgid(s->s_user_ns, 0);
+		if (gid_valid(gid))
+			root_inode->i_gid = gid;
+
+		root_inode->i_mode |= S_IWUSR;
+		root_inode->i_op = &proc_root_placeholder_inode_operations;
+	}
+
 	s->s_root = d_make_root(root_inode);
 	if (!s->s_root) {
 		pr_err("proc_fill_super: allocate dentry failed\n");
@@ -320,6 +355,11 @@ static int proc_reconfigure(struct fs_context *fc)
 
 static int proc_get_tree(struct fs_context *fc)
 {
+	struct proc_fs_context *ctx = fc->fs_private;
+
+	if (ctx->placeholders && ctx->pidonly != PROC_PIDONLY_ON)
+		return invalfc(fc, "placeholders only supported with subset=pid");
+
 	return get_tree_nodev(fc, proc_fill_super);
 }
 
@@ -360,6 +400,7 @@ static void proc_kill_sb(struct super_block *sb)
 
 	kill_anon_super(sb);
 	if (fs_info) {
+		xa_destroy(&fs_info->placeholder_entries);
 		put_pid_ns(fs_info->pid_ns);
 		put_cred(fs_info->mounter_cred);
 		kfree_rcu(fs_info, rcu);
@@ -412,26 +453,249 @@ static int proc_root_getattr(const struct mnt_idmap *idmap,
 	return 0;
 }
 
+static int proc_root_setattr(const struct mnt_idmap *idmap,
+			     struct dentry *dentry, struct iattr *attr)
+{
+	if (attr->ia_valid & (ATTR_UID | ATTR_GID | ATTR_MODE))
+		return -EPERM;
+	if ((attr->ia_valid & ATTR_SIZE) && attr->ia_size != 0)
+		return -EPERM;
+	return simple_setattr(idmap, dentry, attr);
+}
+
 static struct dentry *proc_root_lookup(struct inode * dir, struct dentry * dentry, unsigned int flags)
 {
+	struct dentry *ret;
+
 	if (!proc_pid_lookup(dentry, flags))
 		return NULL;
 
-	return proc_lookup(dir, dentry, flags);
+	ret = proc_lookup(dir, dentry, flags);
+	if (ret == ERR_PTR(-ENOENT) &&
+	    proc_sb_info(dir->i_sb)->placeholders &&
+	    name_to_int(&dentry->d_name) == ~0U)
+		return simple_lookup(dir, dentry, flags);
+
+	return ret;
+}
+
+static int proc_placeholder_readdir(struct file *file, struct dir_context *ctx)
+{
+	struct inode *dir = file_inode(file);
+	struct proc_fs_info *fs_info = proc_sb_info(dir->i_sb);
+	struct dentry *dentry;
+	unsigned long index;
+
+	lockdep_assert_held(&dir->i_rwsem);
+
+	if (!dir_emit_dots(file, ctx))
+		return 0;
+
+	xa_for_each_range(&fs_info->placeholder_entries, index, dentry,
+			  ctx->pos, FIRST_PROCESS_ENTRY - 1) {
+		struct inode *inode = d_inode(dentry);
+
+		ctx->pos = index;
+
+		if (!dir_emit(ctx, dentry->d_name.name, dentry->d_name.len,
+			      inode->i_ino, fs_umode_to_dtype(inode->i_mode)))
+			return 0;
+
+		ctx->pos++;
+		cond_resched();
+	}
+
+	return 1;
 }
 
 static int proc_root_readdir(struct file *file, struct dir_context *ctx)
 {
+	struct proc_fs_info *fs_info = proc_sb_info(file_inode(file)->i_sb);
+
 	if (ctx->pos < FIRST_PROCESS_ENTRY) {
-		int error = proc_readdir(file, ctx);
+		int error;
+
+		if (unlikely(fs_info->placeholders))
+			error = proc_placeholder_readdir(file, ctx);
+		else
+			error = proc_readdir(file, ctx);
+
 		if (unlikely(error <= 0))
 			return error;
+
 		ctx->pos = FIRST_PROCESS_ENTRY;
 	}
 
 	return proc_pid_readdir(file, ctx);
 }
 
+static int proc_placeholder_add(struct inode *dir, struct dentry *dentry,
+				struct inode *inode)
+{
+	struct proc_fs_info *fs_info = proc_sb_info(dir->i_sb);
+	u32 index;
+	int ret;
+
+	lockdep_assert_held_write(&dir->i_rwsem);
+
+	PROC_I(inode)->placeholder = true;
+
+	ret = xa_alloc(&fs_info->placeholder_entries, &index, dentry,
+		       XA_LIMIT(2, FIRST_PROCESS_ENTRY - 1),
+		       GFP_KERNEL_ACCOUNT);
+	if (ret) {
+		iput(inode);
+		return ret == -EBUSY ? -ENOSPC : ret;
+	}
+
+	dentry->d_fsdata = (void *)(unsigned long)index;
+	d_make_persistent(dentry, inode);
+
+	return 0;
+}
+
+static struct dentry *proc_root_mkdir(const struct mnt_idmap *idmap, struct inode *dir,
+				      struct dentry *dentry, umode_t mode)
+{
+	struct inode *inode;
+	int ret;
+
+	if (!ns_capable(dir->i_sb->s_user_ns, CAP_SYS_ADMIN))
+		return ERR_PTR(-EPERM);
+
+	inode = new_inode(dir->i_sb);
+	if (!inode)
+		return ERR_PTR(-ENOMEM);
+
+	inode->i_ino = get_next_ino();
+	simple_inode_init_ts(inode);
+	make_empty_dir_inode(inode);
+
+	inode->i_uid = dir->i_uid;
+	inode->i_gid = dir->i_gid;
+
+	ret = proc_placeholder_add(dir, dentry, inode);
+	if (ret)
+		return ERR_PTR(ret);
+
+	inc_nlink(dir);
+
+	return NULL;
+}
+
+static const struct file_operations proc_placeholder_file_operations = {};
+
+static const struct inode_operations proc_placeholder_file_inode_operations = {
+	.setattr	= proc_root_setattr,
+};
+
+static int proc_root_create(const struct mnt_idmap *idmap, struct inode *dir,
+			    struct dentry *dentry, umode_t mode)
+{
+	struct inode *inode;
+
+	if (!ns_capable(dir->i_sb->s_user_ns, CAP_SYS_ADMIN))
+		return -EPERM;
+
+	inode = new_inode(dir->i_sb);
+	if (!inode)
+		return -ENOMEM;
+
+	inode->i_ino = get_next_ino();
+	simple_inode_init_ts(inode);
+
+	inode->i_mode = S_IFREG | 0644;
+	inode->i_uid = dir->i_uid;
+	inode->i_gid = dir->i_gid;
+
+	inode->i_op = &proc_placeholder_file_inode_operations;
+	inode->i_fop = &proc_placeholder_file_operations;
+
+	return proc_placeholder_add(dir, dentry, inode);
+}
+
+static const struct inode_operations proc_placeholder_symlink_inode_operations = {
+	.get_link	= simple_get_link,
+	.setattr	= proc_root_setattr,
+};
+
+static int proc_root_symlink(const struct mnt_idmap *idmap, struct inode *dir,
+			     struct dentry *dentry, const char *symname)
+{
+	struct inode *inode;
+
+	if (!ns_capable(dir->i_sb->s_user_ns, CAP_SYS_ADMIN))
+		return -EPERM;
+
+	inode = new_inode(dir->i_sb);
+	if (!inode)
+		return -ENOMEM;
+
+	inode->i_link = kstrdup(symname, GFP_KERNEL_ACCOUNT);
+	if (!inode->i_link) {
+		iput(inode);
+		return -ENOMEM;
+	}
+
+	inode->i_ino = get_next_ino();
+	simple_inode_init_ts(inode);
+
+	inode->i_mode = S_IFLNK | 0777;
+	inode->i_uid = dir->i_uid;
+	inode->i_gid = dir->i_gid;
+	inode->i_size = strlen(symname);
+	inode->i_op = &proc_placeholder_symlink_inode_operations;
+
+	return proc_placeholder_add(dir, dentry, inode);
+}
+
+static void proc_placeholder_remove(struct inode *dir, struct dentry *dentry)
+{
+	struct proc_fs_info *fs_info = proc_sb_info(dir->i_sb);
+	unsigned long index;
+
+	lockdep_assert_held_write(&dir->i_rwsem);
+
+	index = (unsigned long)dentry->d_fsdata;
+
+	xa_erase(&fs_info->placeholder_entries, index);
+	dentry->d_fsdata = NULL;
+}
+
+static int proc_root_unlink(struct inode *dir, struct dentry *dentry)
+{
+	int ret;
+
+	if (!ns_capable(dir->i_sb->s_user_ns, CAP_SYS_ADMIN))
+		return -EPERM;
+
+	if (!PROC_I(d_inode(dentry))->placeholder)
+		return -EPERM;
+
+	ret = simple_unlink(dir, dentry);
+	if (!ret)
+		proc_placeholder_remove(dir, dentry);
+
+	return ret;
+}
+
+static int proc_root_rmdir(struct inode *dir, struct dentry *dentry)
+{
+	int ret;
+
+	if (!ns_capable(dir->i_sb->s_user_ns, CAP_SYS_ADMIN))
+		return -EPERM;
+
+	if (!PROC_I(d_inode(dentry))->placeholder)
+		return -EPERM;
+
+	ret = simple_rmdir(dir, dentry);
+	if (!ret)
+		proc_placeholder_remove(dir, dentry);
+
+	return ret;
+}
+
 /*
  * The root /proc directory is special, as it has the
  * <pid> directories. Thus we don't use the generic
@@ -452,6 +716,20 @@ static const struct inode_operations proc_root_inode_operations = {
 	.getattr	= proc_root_getattr,
 };
 
+/*
+ * proc root with placeholders can do a bit more...
+ */
+static const struct inode_operations proc_root_placeholder_inode_operations = {
+	.lookup		= proc_root_lookup,
+	.getattr	= proc_root_getattr,
+	.setattr	= proc_root_setattr,
+	.mkdir		= proc_root_mkdir,
+	.create		= proc_root_create,
+	.symlink	= proc_root_symlink,
+	.unlink		= proc_root_unlink,
+	.rmdir		= proc_root_rmdir,
+};
+
 /*
  * This is the root "inode" in the /proc tree..
  */
diff --git a/include/linux/proc_fs.h b/include/linux/proc_fs.h
index b316a52e4a68..91238998a0f0 100644
--- a/include/linux/proc_fs.h
+++ b/include/linux/proc_fs.h
@@ -9,6 +9,7 @@
 #include <linux/types.h>
 #include <linux/fs.h>
 #include <linux/ioctl.h>
+#include <linux/xarray.h>
 
 struct proc_dir_entry;
 struct seq_file;
@@ -176,6 +177,8 @@ struct proc_fs_info {
 	const struct cred *mounter_cred;
 	enum proc_hidepid hide_pid;
 	enum proc_pidonly pidonly;
+	bool placeholders;
+	struct xarray placeholder_entries;
 	struct rcu_head rcu;
 };
 

---
base-commit: 9cf8c00eb41ff7cbedf3a3ee9ba77fd49d7dfb06
change-id: 20261209-proc_placeholders-673999de2a55

Best regards,
--  
Nikolas Kraetzschmar <dev@nkraetzschmar.xyz>

