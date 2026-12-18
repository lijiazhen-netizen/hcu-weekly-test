# HCU Weekly Test

每周编译 Torch，将本次编译得到的 wheel 打入 Megatron 镜像，并使用该镜像并行执行 Torch 全量测试和 Megatron 单测。

```mermaid
flowchart TD
    A[确定 Torch / Megatron 提交] --> B[编译 Torch manylinux wheel]
    B --> C[使用本次 wheel 构建 Megatron 镜像]
    C --> D[推送 Harbor 并获取镜像 digest]
    D --> E[Torch full · 8 卡]
    D --> F[Megatron 选定单测 · 8 卡]
    E --> G[Weekly 测试汇总]
    F --> G
```

默认每周六北京时间 00:00 触发 `weekly.yml`，也支持手动运行。三个 workflow 的职责如下。

| Workflow | 职责 | 执行脚本 |
| --- | --- | --- |
| [`weekly.yml`](.github/workflows/weekly.yml) | 确定提交、编译 Torch、构建 Megatron 镜像、并行调用两个测试 workflow、汇总 | `scripts/plan.js`、`scripts/build_torch.sh`、`scripts/build_megatron_image.sh`、`scripts/summary.sh` |
| [`torch-full.yml`](.github/workflows/torch-full.yml) | Torch 全量测试及报告，可独立手动触发 | `scripts/test_torch.sh`、`scripts/report_torch.sh` |
| [`megatron-test.yml`](.github/workflows/megatron-test.yml) | Megatron 单测，可独立手动触发 | `scripts/test_megatron.sh` |

测试 workflow 使用 `workflow_call` 接收 weekly 构建出的同一个镜像 digest 和源码提交；也提供 `workflow_dispatch`，便于只重跑一类测试。编译配置和测试命令在 `scripts/` 下维护。

## 第一版环境

| 项目 | 默认值 |
| --- | --- |
| Torch 仓库 / 分支 | `HYGON-AI/pytorch-das` / `2.13.0-dev` |
| Megatron 仓库 / 分支 | `HYGON-AI/Megatron-LM-das` / `core_v0.19.2` |
| DTK / Python | 26.10 / 3.12 |
| Torch 编译环境 | 现有 2.13 HCU CI 使用的 Rocky Linux manylinux 编译环境 |
| Megatron 镜像基础环境 | DTK 26.10 Ubuntu 22.04 Python 3.12 |
| Torch 测试 | `hcu-torch-ci run --mode full --skip-installed-dependencies --policy report-only` |
| Megatron 测试 | `tests/bw1100/pr/run_unit_tests.sh`，由 `MEGATRON_TEST_BUCKET` 选择用例 |

Megatron 当前 Dockerfile 的默认 Torch 版本为 2.13.0。第一版只配置这组 DTK / Python，后续可扩展其他编译和运行环境。

## 流水线

1. 解析两个仓库的 ref 为具体 commit，后续 checkout 均使用对应 SHA。
2. `scripts/build_torch.sh` 安装 DTK、调用 Torch 仓库的 `scripts/build_hcu.sh` 和 `scripts/build_hcu_manylinux.sh` 编译 wheel，通过 Actions artifact 传给镜像构建 job。
3. 从所选 Megatron commit 读取 `docker/Dockerfile`。`scripts/prepare_megatron_dockerfile.py` 生成本次构建专用的 Dockerfile，把 Torch 的 pip 下载替换为本次 wheel；保留 Megatron 原有组件安装流程。BuildKit 挂载 wheel 目录，避免把原始 wheel 额外复制进最终镜像。pip constraint 固定这次编译的 Torch 版本。
4. 在构建完成的镜像中校验 Torch 的包版本和 `git_version`，然后推送到 `<HARBOR_SITE>/<HARBOR_NAMESPACE>/megatron-weekly:<run-id>-<run-attempt>`。两个测试 job 都引用推送得到的同一个 digest。
5. Torch 全量 job 调用现有 `hcu-torch-ci` 工具，包含普通全量、分布式和 `test_nn`；使用镜像已有 Torch 和组件，仅补齐缺少的测试依赖。沿用 full 模式的 `report-only` 策略，实际 case 失败数查看报告。
6. Megatron job 复用仓库的单测入口及工作区准备脚本。测试范围由研发确认后配置 `MEGATRON_TEST_BUCKET`，例如 `tests/unit_tests/transformer`。配置完成后，两个测试 job 可同时申请各自的 8 卡 Runner；实际并发取决于 Runner 容量。
7. 上传 Torch `test-reports/` 和 Megatron `ci-logs/`，在 Actions Summary 显示镜像、源代码提交与各阶段状态。

## GitHub Actions 配置

Settings → Secrets and variables → Actions → Variables

| Variable | 说明 |
| --- | --- |
| `HARBOR_SITE` | Harbor registry 主机地址 |
| `HARBOR_NAMESPACE` | weekly 镜像推送使用的命名空间 |
| `PYPI_URL` | 内部 Python 软件源根地址 |
| `RESOURCE_SERVER_URL` | DTK、MAGMA、AICC 等资源服务器根地址 |
| `RCCL_TEST` | 与 Megatron 镜像构建一致的 rccl-tests 源码地址 |
| `RUN_NHC` | 与 Megatron 镜像构建一致的 run_nhc 源码地址 |
| `TORCH_REPOSITORY` / `TORCH_REF` | 可选，默认值见上方环境表 |
| `MEGATRON_REPOSITORY` / `MEGATRON_REF` | 可选，默认值见上方环境表 |
| `HCU_TORCH_CI_VERSION` | 可选，默认 `0.5.10`，需要支持 `--skip-installed-dependencies` |
| `MEGATRON_TEST_BUCKET` | 可选，待研发确认测试范围后填写。为空时跳过 Megatron 单测 job |
| `DAS_HCU_MEGATRON_WHEEL` | 可选，Megatron 准备脚本支持的预编译 hcu-megatron 扩展 wheel |

Secrets

| Secret | 说明 |
| --- | --- |
| `HARBOR_USERNAME` / `HARBOR_PASSWORD` | Harbor 登录，须有 weekly 镜像 push 权限 |
| `GITLAB_TOKEN` | Torch 测试工具拉取基线仓库所用的 token（若该基线需要认证） |

Runner 要能访问内部软件源、Harbor 和资源服务器。

| Runner label | 用途 |
| --- | --- |
| `hygon-cpu` | 解析源码提交和汇总 weekly 结果 |
| `hygon-build` | Torch wheel 编译 |
| `hygon-image-build` | Docker BuildKit 构建和推送 Megatron 镜像，支持 `docker buildx` |
| `hygon-bw1100-8card` | 每个测试 job 使用 8 张 HCU 卡，复用现有 K8s Runner 的设备和镜像拉取配置 |

个人仓库先完成 workflow 开发。实际运行需要将这些 Runner 授权给仓库，或迁入组织后使用组织 Runner，同时配置以上变量和 Secrets。Torch wheel artifact 保留 7 天，需要对应的 Actions artifact 存储额度。

## 手动运行

在 Actions 中选择 **HCU Weekly Test → Run workflow**。可以临时指定 `torch_ref`、`megatron_ref` 和 `megatron_bucket`。未输入时使用仓库变量或默认值。Megatron 的用例清单由其仓库维护，weekly 只传入测试范围。

已构建镜像可以从 weekly 的 Summary 中取得 `Image`、`Torch commit`、`Megatron commit`、`Torch wheel version`。需要单独重跑时，在 Actions 中选择 **Torch Full Test** 或 **Megatron Unit Test**，填写对应镜像 digest、commit 和完整 wheel 版本；Megatron 另需填写测试 `bucket`。
