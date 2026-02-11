# Architecture Diagrams Overview

Three comprehensive architecture diagrams have been created to visualize the ORAS PoC.

## Quick Reference

| Diagram | Purpose | File Size | Best For |
|---------|---------|-----------|----------|
| **Architecture** | System overview | 330 KB | High-level understanding |
| **Workflow** | Step-by-step sequence | 679 KB | Detailed process flow |
| **Data Flow** | Data & state management | 473 KB | Understanding data lifecycle |

## View Diagrams

- [Architecture Overview](docs/oras_architecture.png)
- [Workflow Sequence](docs/oras_workflow.png)
- [Data Flow & State](docs/oras_dataflow.png)

## Generate Diagrams

```bash
# Prerequisites
brew install graphviz
pipenv install

# Generate all diagrams
./docs/generate_all_diagrams.sh

# Or individually
pipenv run python docs/generate_architecture_diagram.py
pipenv run python docs/generate_detailed_workflow.py
pipenv run python docs/generate_dataflow_diagram.py
```

## Documentation

- [Detailed Diagram Documentation](docs/README.md)
- [Complete Diagrams Summary](docs/DIAGRAMS-SUMMARY.md)

## Key Features Visualized

✅ Producer-Consumer architecture
✅ OCI Registry as central hub
✅ ORAS CLI for all operations
✅ Version management with tags
✅ State tracking and transitions
✅ Continuous monitoring daemon
✅ Auto-pull on detection
✅ Application integration

---

For complete documentation, see [README.md](README.md)
