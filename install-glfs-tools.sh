#!/bin/bash

set -e

: << inline_doc
Installs a set-up to build GLFS packages.
You can set these variables:
TRACKING_DIR  : where the installed package file is kept.
                (default /var/lib/jhalfs/GLFS)
INITSYS       : which books do you want? 'sysv' or 'systemd' (default sysv)
GLFS_ROOT     : where the installed tools will be installed, relative to $HOME.
                Must start with a '/' (default /glfs_root)
GLFS_COMMIT   : any commit (branch/tag/sha)
                (default trunk)
LFS_COMMIT    : any commit (branch/tag/sha)
                (default trunk)
Examples:
1 - If you plan to use the tools to build GLFS on top of LFS, but you did not
use jhalfs, or forgot to include the jhalfs-glfs tools:
(as root) mkdir -p /var/lib/jhalfs/GLFS && chown -R <user> /var/lib/jhalfs
(as user) INITSYS=<your system> ./install-glfs-tools.sh
2 - To install with only user privileges (default to sysv):
TRACKING_DIR=$HOME/glfs_root/trackdir ./install-glfs-tools.sh

This script can also be called automatically after running make in this
directory. The parameters will then be taken from the configuration file.
inline_doc


# VT100 colors
declare -r  BLACK=$'\e[1;30m'
declare -r  DK_GRAY=$'\e[0;30m'

declare -r  RED=$'\e[31m'
declare -r  GREEN=$'\e[32m'
declare -r  YELLOW=$'\e[33m'
declare -r  BLUE=$'\e[34m'
declare -r  MAGENTA=$'\e[35m'
declare -r  CYAN=$'\e[36m'
declare -r  WHITE=$'\e[37m'

declare -r  OFF=$'\e[0m'
declare -r  BOLD=$'\e[1m'
declare -r  REVERSE=$'\e[7m'
declare -r  HIDDEN=$'\e[8m'

declare -r  tab_=$'\t'
declare -r  nl_=$'\n'

declare -r   DD_BORDER="${BOLD}==============================================================================${OFF}"
declare -r   SD_BORDER="${BOLD}------------------------------------------------------------------------------${OFF}"
declare -r STAR_BORDER="${BOLD}******************************************************************************${OFF}"
declare -r dotSTR=".................." # Format display of parameters and versions

# bold yellow > <  pair
declare -r R_arrow=$'\e[1;33m>\e[0m'
declare -r L_arrow=$'\e[1;33m<\e[0m'
VERBOSITY=1

# Take parameters from "configuration" if $1="auto"
if [ "$1" = auto ]; then
  [[ $VERBOSITY > 0 ]] && echo -n "Loading configuration ... "
  source configuration
  [[ $? > 0 ]] && echo -e "\nconfiguration could not be loaded" && exit 2
  [[ $VERBOSITY > 0 ]] && echo "OK"
fi

if [ "$BOOK_GLFS" = y ]; then
## Read variables and sanity checks
  [[ "$BRANCH" = y ]] && GLFS_COMMIT=$COMMIT
  [[ "$WORKING_COPY" = y ]] && GLFS_BOOK=$BOOK
  [[ "$BOOK" = "**EDIT ME**" ]] &&
    echo You have not set the GLFS working copy location && exit 1
  [[ "$LFS_BRANCH" = y ]] && LFS_COMMIT=$GLFS_LFS_COMMIT
  [[ "$LFS_WORKING_COPY" = y ]] && LFS_BOOK=$GLFS_LFS_BOOK
  [[ "$LFS_BOOK" = "**EDIT ME**" ]] &&
    echo You have not set the LFS working copy location && exit 1
fi

COMMON_DIR="common"
# glfs-tool envars
GLFS_TOOL='y'
BUILDDIR=$(cd ~;pwd)
GLFS_ROOT="${GLFS_ROOT:=/glfs_root}"
TRACKING_DIR="${TRACKING_DIR:=/var/lib/jhalfs/GLFS}"
INITSYS="${INITSYS:=sysv}"
GLFS_COMMIT=${GLFS_COMMIT:=trunk}
LFS_COMMIT=${LFS_COMMIT:=trunk}
GLFS_XML=${GLFS_XML:=glfs-xml}
LFS_XML=${LFS_XML:=lfs-xml}

# Validate the configuration:
PARAMS="GLFS_ROOT TRACKING_DIR INITSYS GLFS_XML LFS_XML"
if [ "$WORKING_COPY" = y ]; then
  PARAMS="$PARAMS WORKING_COPY GLFS_BOOK"
else
  PARAMS="$PARAMS GLFS_COMMIT"
fi
if [ "$LFS_WORKING_COPY" = y ]; then
  PARAMS="$PARAMS LFS_WORKING_COPY LFS_BOOK"
else
  PARAMS="$PARAMS LFS_COMMIT"
fi
# Format for displaying parameters:
declare -r PARAM_VALS='${config_param}${dotSTR:${#config_param}} ${L_arrow}${BOLD}${!config_param}${OFF}${R_arrow}'

for config_param in $PARAMS; do
  echo -e "`eval echo $PARAM_VALS`"
done

echo "${SD_BORDER}${nl_}"
echo -n "Are you happy with these settings? yes/no (no): "
read ANSWER
if [ x$ANSWER != "xyes" ] ; then
  echo "${nl_}Rerun make and fix your settings.${nl_}"
  exit
fi
[[ $VERBOSITY > 0 ]] && echo "${SD_BORDER}${nl_}"

#*******************************************************************#
[[ $VERBOSITY > 0 ]] && echo -n "Loading function <func_check_version.sh> ..."
source $COMMON_DIR/libs/func_check_version.sh
[[ $? > 0 ]] && echo " function module did not load.." && exit 2
[[ $VERBOSITY > 0 ]] && echo " OK"

[[ $VERBOSITY > 0 ]] && echo "${SD_BORDER}${nl_}"

# Check for build prerequisites.
echo
  check_alfs_tools
echo "${SD_BORDER}${nl_}"

# Install the files
[[ $VERBOSITY > 0 ]] && echo -n "Populating the ${BUILDDIR}${GLFS_ROOT} directory "
[[ ! -d ${BUILDDIR}${GLFS_ROOT} ]] && mkdir -pv ${BUILDDIR}${GLFS_ROOT}
rm -rf ${BUILDDIR}${GLFS_ROOT}/*
cp -r GLFS/* ${BUILDDIR}${GLFS_ROOT}
cp -r menu ${BUILDDIR}${GLFS_ROOT}
cp $COMMON_DIR/progress_bar.sh ${BUILDDIR}${GLFS_ROOT}
cp README.GLFS CHEATSHEET.GLFS ${BUILDDIR}${GLFS_ROOT}
[[ $VERBOSITY > 0 ]] && echo "... OK"

# Clean-up
[[ $VERBOSITY > 0 ]] && echo -n "Cleaning the ${BUILDDIR}${GLFS_ROOT} directory "
# We do not want to keep an old version of the book:
rm -rf ${BUILDDIR}${GLFS_ROOT}/$GLFS_XML
rm -rf ${BUILDDIR}${GLFS_ROOT}/$LFS_XML

# Set some harcoded envars to their proper values
sed -i s@tracking-dir@$TRACKING_DIR@ \
    ${BUILDDIR}${GLFS_ROOT}/{Makefile,gen-makefile.sh,gen_pkg_book.sh}

# Fix menuconfig for GLFS
pushd ${BUILDDIR}${GLFS_ROOT}/menu
patch menuconfig.py ../glfs-menu.patch
popd

# Ensures the tracking directory exists.
# Throws an error if it does not exist and the user does not
# have write permission to create it.
# If it exists, does nothing.
mkdir -p $TRACKING_DIR
[[ $VERBOSITY > 0 ]] && echo "... OK"

[[ -z "$GLFS_BOOK" ]] ||
[[ $GLFS_BOOK = $BUILDDIR$GLFS_ROOT/$GLFS_XML ]] || {
[[ $VERBOSITY > 0 ]] && echo -n "Retrieving GLFS working copy (may take some time) "
cp -a $GLFS_BOOK $BUILDDIR$GLFS_ROOT/$GLFS_XML
[[ $VERBOSITY > 0 ]] && echo "... OK"
}

[[ -z "$LFS_BOOK" ]] ||
[[ $LFS_BOOK = $BUILDDIR$GLFS_ROOT/$LFS_XML ]] || {
[[ $VERBOSITY > 0 ]] && echo -n "Retrieving the LFS working copy (may take some time) "
cp -a $LFS_BOOK $BUILDDIR$GLFS_ROOT/$LFS_XML
[[ $VERBOSITY > 0 ]] && echo "... OK"
}

[[ $VERBOSITY > 0 ]] && echo "Initializing the GLFS tool directory "
make -j1 -C $BUILDDIR$GLFS_ROOT \
     TRACKING_DIR=$TRACKING_DIR \
     REV=$INITSYS            \
     LFS_XML=$BUILDDIR$GLFS_ROOT/$LFS_XML      \
     LFS-BRANCH=${LFS_COMMIT}                      \
     GLFS_XML=$BUILDDIR$GLFS_ROOT/$GLFS_XML      \
     GLFS-BRANCH=${GLFS_COMMIT}                    \
     $BUILDDIR$GLFS_ROOT/packages.xml
[[ $VERBOSITY > 0 ]] && echo "... OK"

