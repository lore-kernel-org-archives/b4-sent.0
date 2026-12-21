From: Mark Korenberg <socketpair@gmail.com>
Date: Mon, 21 Dec 2026 12:29:16 +0500
Subject: [PATCH] mkfs: reflink file data into the image when possible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-mkfs-proto-reflink-v1-1-691b85a37734@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x2MQQqAIBAAvyJ7biEXNOgr0SFzq6XS0Igg+nvSc
 RhmHsichDO06oHEl2SJoYCuFIzLEGZG8YWBarKaSOO+ThmPFM+IiadNwopkjPbO0dBYhhIeRcj
 9T7v+fT/c52iEZAAAAA==
X-Change-ID: 20261221-mkfs-proto-reflink-2551dbb2a76e
To: linux-xfs@vger.kernel.org
Cc: Andrey Albershteyn <aalbersh@kernel.org>, 
 Mark Korenberg <socketpair@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797838155; l=7775;
 i=socketpair@gmail.com; s=20261221; h=from:subject:message-id;
 bh=TKWxPc9T6QmSdAIDyX4hrVkJY4vsRrq0l16vIowvI/Y=;
 b=xkgEPTzdC/myZac1ZtRU9QTdd9fvS24ep3hPpSVyej4MJZtPlA7zgQJFxr4u8tU/TFZHyBz05
 /i3K3NOSnBnDw3XFLWdae49LXtxi2WXB1kYYuLosPbwJdc8bAhxBxI7
X-Developer-Key: i=socketpair@gmail.com; a=ed25519;
 pk=wsSr4x+6RODps8jIyUqEEoQJyGcF13SK5Wj8cVy8c/0=
X-Endpoint-Received: by B4 Relay for socketpair@gmail.com/20261221 with auth_id=1946
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When populating a filesystem with -p, try to FICLONERANGE file data into
the image instead of copying it.  This works if the image is a regular
file on the same reflink-capable filesystem as the source files;
otherwise the data is copied as before.

Add -p reflink=0 to disable this, and report how much data was
reflinked unless -q is given.

Signed-off-by: Mark Korenberg <socketpair@gmail.com>
---
Tested on btrfs (reflink) and tmpfs (copy) with -b size=1k/4k/64k, V4
and reflink=0: xfs_repair -n is clean, xfs_db rdump matches the source.
---
 man/man8/mkfs.xfs.8.in |  6 ++++
 mkfs/proto.c           | 80 +++++++++++++++++++++++++++++++++++++++++++++++++-
 mkfs/proto.h           |  4 ++-
 mkfs/xfs_mkfs.c        | 21 +++++++++++--
 4 files changed, 106 insertions(+), 5 deletions(-)

diff --git a/man/man8/mkfs.xfs.8.in b/man/man8/mkfs.xfs.8.in
index ed5b0b45..30701122 100644
--- a/man/man8/mkfs.xfs.8.in
+++ b/man/man8/mkfs.xfs.8.in
@@ -1195,6 +1195,12 @@ If set to 1, slashes ("/") in the first token of each line of the prototype file
 are converted to spaces.
 This enables the creation of a filesystem containing filenames with spaces.
 By default, this is set to 0.
+.TP
+.BI reflink= value
+If set to 1, mkfs will reflink file data into the image instead of copying it
+where possible, i.e. if the data device is a regular file on the same
+reflink-capable filesystem as the source files.
+By default, this is set to 1.
 .RE
 .TP
 .B \-q
diff --git a/mkfs/proto.c b/mkfs/proto.c
index f17ed3b8..7af7970a 100644
--- a/mkfs/proto.c
+++ b/mkfs/proto.c
@@ -29,6 +29,10 @@ static void walk_dir(struct xfs_mount *mp, struct xfs_inode *pip,
 		struct fsxattr *fsxp, char *path_buf, int path_len);
 static int preserve_atime;
 static int slashes_are_spaces;
+static int use_reflink;
+
+static uint64_t data_bytes;
+static uint64_t reflinked_bytes;
 
 /*
  * Use this for block reservations needed for mkfs's conditions
@@ -299,6 +303,58 @@ writesymlink(
 	}
 }
 
+/*
+ * Try to reflink file data into the image.  Returns the number of bytes
+ * cloned from @pos; the caller copies the rest.  The partial EOF block is
+ * never cloned.
+ */
+static uint64_t
+clonefile_range(
+	struct xfs_inode	*ip,
+	int			fd,
+	off_t			pos,
+	uint64_t		len)
+{
+	struct xfs_mount	*mp = ip->i_mount;
+	xfs_fileoff_t		bno = XFS_B_TO_FSBT(mp, pos);
+	uint64_t		cloned = 0;
+	int			error;
+
+	if (pos % mp->m_sb.sb_blocksize)
+		return 0;
+	len = rounddown_64(len, mp->m_sb.sb_blocksize);
+	if (!len)
+		return 0;
+
+	error = -libxfs_alloc_file_space(ip, pos, len, 0);
+	if (error)
+		fail(_("error allocating space for a file"), error);
+
+	while (cloned < len) {
+		struct xfs_bmbt_irec	map;
+		struct xfs_clone_args	args;
+		int			nmap = 1;
+
+		error = -libxfs_bmapi_read(ip, bno,
+				XFS_B_TO_FSB(mp, len - cloned), &map, &nmap, 0);
+		if (error || nmap != 1 || !xfs_bmap_is_written_extent(&map))
+			break;
+
+		args.src_fd = fd;
+		args.src_offset = pos + cloned;
+		args.src_length = XFS_FSB_TO_B(mp, map.br_blockcount);
+		args.dest_offset =
+			BBTOB(XFS_FSB_TO_DADDR(mp, map.br_startblock));
+		if (ioctl(mp->m_ddev_targp->bt_fd, XFS_IOC_CLONE_RANGE, &args))
+			break;
+
+		cloned += args.src_length;
+		bno += map.br_blockcount;
+	}
+
+	return cloned;
+}
+
 static void
 writefile_range(
 	struct xfs_inode	*ip,
@@ -308,6 +364,7 @@ writefile_range(
 	uint64_t		len)
 {
 	static char		buf[131072];
+	uint64_t		cloned;
 	int			error;
 
 	if (XFS_IS_REALTIME_INODE(ip)) {
@@ -317,6 +374,14 @@ writefile_range(
 		exit(1);
 	}
 
+	data_bytes += len;
+	if (use_reflink) {
+		cloned = clonefile_range(ip, fd, pos, len);
+		reflinked_bytes += cloned;
+		pos += cloned;
+		len -= cloned;
+	}
+
 	while (len > 0) {
 		ssize_t		read_len;
 
@@ -997,10 +1062,13 @@ parse_proto(
 	struct fsxattr		*fsx,
 	struct proto_source	*protosource,
 	int			proto_slashes_are_spaces,
-	int			proto_preserve_atime)
+	int			proto_preserve_atime,
+	int			proto_reflink,
+	int			quiet)
 {
 	preserve_atime = proto_preserve_atime;
 	slashes_are_spaces = proto_slashes_are_spaces;
+	use_reflink = proto_reflink;
 
 	/*
 	 * In case of a file input, we will use the prototype file logic else
@@ -1016,6 +1084,16 @@ parse_proto(
 	case PROTO_SRC_NONE:
 		fail(_("invalid or unreadable source path"), ENOENT);
 	}
+
+	if (!quiet && data_bytes) {
+		uint64_t	permille = reflinked_bytes * 1000 / data_bytes;
+
+		printf(_("Reflinked %llu of %llu bytes of data (%llu.%llu%%)\n"),
+				(unsigned long long)reflinked_bytes,
+				(unsigned long long)data_bytes,
+				(unsigned long long)permille / 10,
+				(unsigned long long)permille % 10);
+	}
 }
 
 /* Create a sb-rooted metadata file. */
diff --git a/mkfs/proto.h b/mkfs/proto.h
index 476f7851..f2b5a8f5 100644
--- a/mkfs/proto.h
+++ b/mkfs/proto.h
@@ -20,7 +20,9 @@ struct proto_source setup_proto(char *fname);
 void parse_proto(struct xfs_mount *mp, struct fsxattr *fsx,
 		 struct proto_source *protosource,
 		 int proto_slashes_are_spaces,
-		 int proto_preserve_atime);
+		 int proto_preserve_atime,
+		 int proto_reflink,
+		 int quiet);
 void res_failed(int err);
 
 #endif /* MKFS_PROTO_H_ */
diff --git a/mkfs/xfs_mkfs.c b/mkfs/xfs_mkfs.c
index e56efff6..64579841 100644
--- a/mkfs/xfs_mkfs.c
+++ b/mkfs/xfs_mkfs.c
@@ -129,6 +129,7 @@ enum {
 	P_FILE = 0,
 	P_ATIME,
 	P_SLASHES,
+	P_REFLINK,
 	P_MAX_OPTS,
 };
 
@@ -739,6 +740,7 @@ static struct opt_params popts = {
 		[P_FILE] = "file",
 		[P_ATIME] = "atime",
 		[P_SLASHES] = "slashes_are_spaces",
+		[P_REFLINK] = "reflink",
 		[P_MAX_OPTS] = NULL,
 	},
 	.subopt_params = {
@@ -758,6 +760,12 @@ static struct opt_params popts = {
 		  .maxval = 1,
 		  .defaultval = 1,
 		},
+		{ .index = P_REFLINK,
+		  .conflicts = { { NULL, LAST_CONFLICT } },
+		  .minval = 0,
+		  .maxval = 1,
+		  .defaultval = 1,
+		},
 	},
 };
 
@@ -1113,6 +1121,7 @@ struct cli_params {
 	int	is_supported;
 	int	proto_slashes_are_spaces;
 	int	proto_atime;
+	int	proto_reflink;
 	int	data_concurrency;
 	int	log_concurrency;
 	int	rtvol_concurrency;
@@ -1241,8 +1250,8 @@ usage( void )
 /* label */		[-L label (maximum 12 characters)]\n\
 /* naming */		[-n size=num,version=2|ci,ftype=0|1,parent=0|1]]\n\
 /* no-op info only */	[-N]\n\
-/* prototype file */	[-p fname]\n\
-/* populate from directory */	[-p dirname,atime=0|1]\n\
+/* prototype file */	[-p fname,reflink=0|1]\n\
+/* populate from directory */	[-p dirname,atime=0|1,reflink=0|1]\n\
 /* quiet */		[-q]\n\
 /* realtime subvol */	[-r extsize=num,size=num,rtdev=xxx,rgcount=n,rgsize=n,\n\
 			    concurrency=num,zoned=0|1,start=n,reserved=n]\n\
@@ -2201,6 +2210,9 @@ proto_opts_parser(
 	case P_ATIME:
 		cli->proto_atime = getnum(value, opts, subopt);
 		break;
+	case P_REFLINK:
+		cli->proto_reflink = getnum(value, opts, subopt);
+		break;
 	case P_FILE:
 		fallthrough;
 	default:
@@ -6106,6 +6118,7 @@ main(
 		.rtvol_concurrency = -1, /* auto detect non-mechanical rtdev */
 		.autofsck = FSPROP_AUTOFSCK_UNSET,
 		.imaxpct = -1, /* set sb_imax_pct automatically */
+		.proto_reflink = 1, /* reflink file data if possible */
 	};
 	struct mkfs_params	cfg = {};
 
@@ -6478,7 +6491,9 @@ main(
 	parse_proto(mp, &cli.fsx,
 			&protosource,
 			cli.proto_slashes_are_spaces,
-			cli.proto_atime);
+			cli.proto_atime,
+			cli.proto_reflink,
+			quiet);
 
 	/*
 	 * Protect ourselves against possible stupidity

---
base-commit: e02d0a8efd81d454481641c9bd5680b5febb1261
change-id: 20261221-mkfs-proto-reflink-2551dbb2a76e

Best regards,
-- 
Mark Korenberg <socketpair@gmail.com>

