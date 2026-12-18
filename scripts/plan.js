module.exports = async function plan({ github, core }) {
  for (const name of ['HARBOR_SITE', 'HARBOR_NAMESPACE', 'PYPI_URL', 'RESOURCE_SERVER_URL', 'RCCL_TEST', 'RUN_NHC']) {
    if (!process.env[name]) {
      throw new Error(`Repository variable ${name} is required`);
    }
  }

  async function resolve(repository, ref) {
    const [owner, repo] = repository.split('/');
    const { data } = await github.rest.repos.getCommit({ owner, repo, ref });
    return data.sha;
  }

  const torch = await resolve(process.env.TORCH_REPOSITORY, process.env.TORCH_REF);
  const megatron = await resolve(process.env.MEGATRON_REPOSITORY, process.env.MEGATRON_REF);
  const bucket = process.env.MEGATRON_TEST_BUCKET || '';
  if (/[\r\n]/.test(bucket)) {
    throw new Error('MEGATRON_TEST_BUCKET must be a single test path or nodeid');
  }
  core.setOutput('torch_sha', torch);
  core.setOutput('megatron_sha', megatron);
  core.setOutput('megatron_bucket', bucket);
  await core.summary.addHeading('Weekly sources')
    .addList([
      `Torch: ${process.env.TORCH_REPOSITORY}@${torch}`,
      `Megatron: ${process.env.MEGATRON_REPOSITORY}@${megatron}`,
      `Megatron bucket: ${bucket || 'not configured (test job skipped)'}`,
    ]).write();
};
