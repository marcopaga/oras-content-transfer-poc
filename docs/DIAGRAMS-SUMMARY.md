# Architecture Diagrams Summary

## Overview

Three comprehensive architecture diagrams have been created using the Python Diagrams library to visualize the ORAS-based JSON Content Transfer PoC.

## Generated Diagrams

### 1. Architecture Overview (`oras_architecture.png`)

**File Size**: 330 KB
**Layout**: Left-to-Right
**Complexity**: Medium

**What It Shows**:
- Complete system architecture with all major components
- Producer cluster (scripts and data)
- OCI Registry (Zot) with storage
- Consumer cluster (monitoring and retrieval)
- ORAS CLI as shared tool
- Numbered data flow (1-23 steps)

**Key Flows**:
1. **Producer Flow** (Blue): Create → Stage → Push to Registry
2. **Consumer Flow - Monitor** (Green): Poll → Query → Check State
3. **Consumer Flow - Pull** (Orange): Detect → Pull → Save → Update State
4. **Application Flow** (Purple): Read Content → Use in App

**Use This Diagram For**:
- Understanding component relationships
- Explaining the system to stakeholders
- Onboarding new developers
- Documentation and presentations

---

### 2. Workflow Sequence (`oras_workflow.png`)

**File Size**: 679 KB
**Layout**: Top-to-Bottom
**Complexity**: High

**What It Shows**:
- Complete workflow through 8 distinct phases
- Step-by-step execution sequence
- User interactions at each phase
- State transitions and dependencies

**The 8 Phases**:

1. **Setup (One-Time)**
   - Install ORAS CLI
   - Start Zot registry
   - Verify components

2. **Producer - Content Creation**
   - Execute publish.sh
   - Generate JSON from template
   - Write to staging

3. **Producer - Push to Registry**
   - Push via ORAS
   - Store as OCI artifact
   - Tag with version and latest

4. **Consumer - Monitoring Setup**
   - Start daemon process
   - Begin polling loop

5. **Consumer - Version Detection**
   - Query registry tags
   - Compare with state file
   - Detect new versions

6. **Consumer - Auto-Pull Content**
   - Execute pull-artifact.sh
   - Download via ORAS
   - Update state file

7. **Application - Content Usage**
   - Read downloaded content
   - Apply business logic

8. **Update Cycle**
   - Producer publishes new version
   - Daemon auto-detects
   - Consumer auto-pulls
   - Continuous operation

**Use This Diagram For**:
- Understanding the complete workflow
- Debugging sequence issues
- Training and tutorials
- Process documentation

---

### 3. Data Flow & State Management (`oras_dataflow.png`)

**File Size**: 473 KB
**Layout**: Left-to-Right
**Complexity**: Medium-High

**What It Shows**:
- How data transforms through the system
- Content lifecycle from template to application
- State management and transitions
- Storage and retrieval patterns

**Key Elements**:

**Content Source → Processing**:
- Template with placeholders ({{UUID}}, {{VERSION}}, etc.)
- Variable substitution
- JSON validation
- Staging area

**Registry Storage** (Immutable):
- Manifest with artifact type and annotations
- Blob storage with SHA256 digests
- Version tags (v1.0.0, v1.1.0, v2.0.0)
- Latest tag (points to current version)

**Consumer State Transitions**:
- Empty (initial state)
- v1.0.0 (first pull)
- v1.1.0 (updated)
- v2.0.0 (current)

**Downloaded Artifacts**:
- Local artifact cache
- Versioned directories
- Immutable copies

**Application Layer**:
- Reads latest content
- Applies configuration
- Uses in business logic

**Monitoring & Logs**:
- Daemon log with timestamps
- Version detection events
- Pull success/failure
- Error tracking

**Use This Diagram For**:
- Understanding data lifecycle
- State management design
- Storage architecture
- Debugging state issues

---

## Color Coding

All diagrams use consistent color coding:

- 🔵 **Blue**: Producer operations (create, push, publish)
- 🟢 **Green**: Consumer monitoring (poll, query, check)
- 🟠 **Orange**: Consumer pull operations (download, update)
- 🟣 **Purple**: Application usage (read, apply, use)
- ⚫ **Gray/Dashed**: Logging and monitoring

## Diagram Comparison

| Aspect | Architecture | Workflow | Data Flow |
|--------|-------------|----------|-----------|
| **Focus** | Components | Sequence | Data lifecycle |
| **Layout** | Left-Right | Top-Bottom | Left-Right |
| **Detail Level** | Medium | High | Medium-High |
| **Best For** | Overview | Step-by-step | Data & state |
| **File Size** | 330 KB | 679 KB | 473 KB |
| **Complexity** | ⭐⭐⭐ | ⭐⭐⭐⭐⭐ | ⭐⭐⭐⭐ |

## When to Use Each Diagram

### Use Architecture Diagram When:
- Presenting to management or stakeholders
- Explaining high-level system design
- Onboarding new team members
- Writing technical proposals
- Creating system documentation

### Use Workflow Diagram When:
- Training developers on the system
- Debugging execution flow
- Writing detailed tutorials
- Documenting procedures
- Understanding phase dependencies

### Use Data Flow Diagram When:
- Explaining state management
- Debugging data issues
- Designing storage strategy
- Understanding content lifecycle
- Documenting data transformations

## Technical Details

### Generation

All diagrams are generated using:
- **Python Diagrams Library**: v0.23.4
- **Graphviz**: v14.1.2
- **Python**: 3.13.5
- **Pipenv**: For dependency management

### Customization

Each diagram can be customized by editing its Python script:
- `generate_architecture_diagram.py`
- `generate_detailed_workflow.py`
- `generate_dataflow_diagram.py`

### Regeneration

To regenerate all diagrams:
```bash
./docs/generate_all_diagrams.sh
```

Or individually:
```bash
pipenv run python docs/generate_architecture_diagram.py
pipenv run python docs/generate_detailed_workflow.py
pipenv run python docs/generate_dataflow_diagram.py
```

## Export Formats

The diagrams are currently in PNG format for easy viewing and embedding. They can be exported to other formats by modifying the `outformat` parameter:

```python
outformat="png"  # Current
outformat="svg"  # Scalable vector graphics
outformat="pdf"  # PDF documents
outformat="jpg"  # JPEG images
```

## Integration

### In Markdown
```markdown
![Architecture](docs/oras_architecture.png)
```

### In HTML
```html
<img src="docs/oras_architecture.png" alt="Architecture" width="800">
```

### In Presentations
- Directly import PNG files into PowerPoint, Keynote, Google Slides
- High resolution suitable for large screens
- Clear labels and color coding

## Maintenance

### When Architecture Changes:
1. Edit the corresponding Python script
2. Regenerate: `./docs/generate_all_diagrams.sh`
3. Commit both script and PNG
4. Update this summary if needed

### Version Control:
- ✅ Commit Python scripts (source)
- ✅ Commit PNG files (generated output)
- ✅ Commit documentation (README files)

## Files Included

```
docs/
├── README.md                           # Diagram descriptions
├── DIAGRAMS-SUMMARY.md                 # This file
├── generate_architecture_diagram.py    # Architecture generator
├── generate_detailed_workflow.py       # Workflow generator
├── generate_dataflow_diagram.py        # Data flow generator
├── generate_all_diagrams.sh            # Generate all at once
├── oras_architecture.png               # Architecture diagram
├── oras_workflow.png                   # Workflow diagram
└── oras_dataflow.png                   # Data flow diagram
```

## Key Insights from Diagrams

### From Architecture Diagram:
- System has clear separation of concerns (Producer, Registry, Consumer)
- ORAS CLI is central to all OCI operations
- State management is local to consumer
- Registry acts as immutable source of truth

### From Workflow Diagram:
- Setup is one-time, operation is continuous
- Producer and consumer are decoupled
- Daemon provides continuous monitoring
- Application usage is independent of monitoring

### From Data Flow Diagram:
- Content lifecycle has clear stages
- State transitions are linear (v1.0.0 → v1.1.0 → v2.0.0)
- Registry storage is immutable
- Multiple consumers can pull same artifacts

## Questions & Answers

**Q: Why three separate diagrams?**
A: Each serves a different purpose - overview vs sequence vs data lifecycle.

**Q: Can I modify the diagrams?**
A: Yes, edit the Python scripts and regenerate.

**Q: Do I need to regenerate manually?**
A: Yes, diagrams are not auto-generated on code changes.

**Q: Can I add more detail?**
A: Yes, add components/edges in Python scripts.

**Q: What if I don't have Graphviz?**
A: Install it: `brew install graphviz`

---

**Created**: 2026-02-10
**Diagrams Version**: 1.0
**Tool**: Python Diagrams 0.23.4 + Graphviz 14.1.2
