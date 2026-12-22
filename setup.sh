#!/usr/bin/env bash
set -e

dir=$(dirname -- "$(realpath -- "$0")")
changed=0

setup_ktest() {
	local repo=https://git.kernel.org/pub/scm/linux/kernel/git/rostedt/linux-ktest.git
	local ktest=$dir/tools/ktest rev file dest
	[[ ! -L $ktest ]] || return 0

	rev=$(git ls-remote --exit-code "$repo" refs/heads/for-next)
	rev=${rev%%$'\t'*}
	if [[ -f $ktest/.revision && $(<"$ktest/.revision") == "$rev" ]]; then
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
	changed=1
}

setup_ktest
if ! "$dir/bin/find-vng" >/dev/null; then
	[[ -z ${VNG:-} ]] || exit 1
	git clone https://github.com/arighi/virtme-ng "$dir/tools/virtme-ng"
	changed=1
fi

if [[ -t 0 && ! -e $dir/tools/busybox-static-builder ]]; then
	printf '\nk-lab needs a statically linked BusyBox for each guest architecture.\n'
	echo 'busybox-static-builder provides scripts to build these binaries.'
	if read -r -p 'Clone busybox-static-builder into tools/? [y/N] ' answer; then
		case ${answer,,} in
			y|yes)
				git clone --quiet https://github.com/rbmarliere/busybox-static-builder "$dir/tools/busybox-static-builder"
				changed=1
				printf '\nTo build a static BusyBox (example: x86_64):\n'
				printf '  cd %q\n' "$dir/tools/busybox-static-builder"
				echo '  ./prepare x86_64    # may install packages via sudo/zypper'
				echo '  ./build x86_64'
				;;
		esac
	fi
fi

for busybox in "$dir"/tools/busybox-static-builder/*/bin/busybox; do
	if [[ -f $busybox && -x $busybox ]]; then
		(( changed )) || echo 'k-lab: nothing to do'
		exit 0
	fi
done

printf '\nStatic BusyBox (one per guest architecture):\n'
echo "  Default: tools/busybox-static-builder/\${KLAB_ARCH}/bin/busybox"
echo '  Override: set BUSYBOX in setup.conf'
