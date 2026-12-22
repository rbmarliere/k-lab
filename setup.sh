#!/usr/bin/env bash
set -e

dir=$(dirname -- "$(realpath -- "$0")")

setup_ktest() {
	local repo=https://git.kernel.org/pub/scm/linux/kernel/git/rostedt/linux-ktest.git
	local ktest=$dir/tools/ktest rev file dest
	[[ ! -L $ktest ]] || return 0

	rev=$(git ls-remote --exit-code "$repo" refs/heads/for-next)
	rev=${rev%%$'\t'*}
	if [[ -f $ktest/.revision && $(<"$ktest/.revision") == "$rev" ]]; then
		printf 'ktest: up to date (%s)\n' "${rev:0:12}"
		return 0
	fi

	printf 'ktest: downloading %s\n' "${rev:0:12}"
	for file in \
		ktest.pl config-bisect.pl sample.conf \
		examples/README \
		examples/{crosstests,kvm,snowball,test,vmware}.conf \
		examples/include/{bisect,bootconfig,defaults,min-config,patchcheck,tests}.conf \
		examples/bootconfigs/{boottrace,functiongraph,tracing}.bconf \
		examples/bootconfigs/config-bootconfig \
		examples/bootconfigs/verify-{boottrace,functiongraph,tracing}.sh; do
		dest=$ktest/$file
		mkdir -p -- "$(dirname -- "$dest")"
		curl -fsSL "$repo/plain/tools/testing/ktest/$file?id=$rev" -o "$dest.tmp"
		case $file in
			*.pl|*.sh) chmod +x "$dest.tmp" ;;
		esac
		mv -- "$dest.tmp" "$dest"
	done
	printf '%s\n' "$rev" > "$ktest/.revision"
}

setup_ktest
if vng=$("$dir/bin/find-vng"); then
	if [[ -z ${VNG:-} && ! -x $dir/tools/virtme-ng/vng ]]; then
		printf 'virtme-ng: using %s\n' "$vng"
		echo 'Symlink tools/virtme-ng to use a local checkout.'
	fi
else
	[[ -z ${VNG:-} ]] || exit 1
	git clone https://github.com/arighi/virtme-ng "$dir/tools/virtme-ng"
fi

if [[ -t 0 && ! -e $dir/tools/busybox-static-builder ]]; then
	echo 'k-lab needs a statically linked BusyBox for each guest architecture.'
	echo 'busybox-static-builder provides scripts to build these binaries.'
	if read -r -p 'Clone busybox-static-builder into tools/? [y/N] ' answer; then
		case ${answer,,} in
			y|yes) git clone https://github.com/rbmarliere/busybox-static-builder "$dir/tools/busybox-static-builder" ;;
		esac
	fi
fi

printf '\nStatic BusyBox (one per guest architecture):\n'
echo "  Default: tools/busybox-static-builder/\${KLAB_ARCH}/bin/busybox"
echo '  Override: set BUSYBOX in setup.conf'
printf '\nTo activate k-lab:\n  source %q/k-lab.sh\n' "$dir"
