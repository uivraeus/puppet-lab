# Minimal "Puppet from a gem" image, used by lab/versions.sh to compare
# Puppet/OpenVox major versions side by side. Not how you'd install Puppet on
# a real node (that's the puppet-agent / openvox-agent OS packages), but the
# language, compiler and Hiera behave the same.
ARG RUBY=3.2
FROM ruby:${RUBY}-slim
ARG GEM=puppet
ARG VERSION
# Old versions need some dependencies pinned to versions that still support
# their Ruby (e.g. "multi_json:1.15.0 facter:4.5.2"), dependency rot in action.
ARG PIN_GEMS=""
RUN for g in ${PIN_GEMS}; do gem install --no-document "${g%%:*}" -v "${g#*:}"; done \
 && gem install --no-document "${GEM}" -v "${VERSION}" \
 && puppet --version
WORKDIR /lab
