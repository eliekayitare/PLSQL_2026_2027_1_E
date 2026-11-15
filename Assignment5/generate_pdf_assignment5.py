import os
import sys
from reportlab.lib.pagesizes import letter
from reportlab.lib import colors
from reportlab.platypus import (
    SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, PageBreak, KeepTogether, HRFlowable, Image
)
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.pdfgen import canvas

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
SCREENSHOTS_DIR = os.path.join(BASE_DIR, "screenshots")
ROOT_DIR = os.path.dirname(BASE_DIR)

# ----------------------------------------------------------------------
# 1. Numbered Canvas for Page X of Y & Headers/Footers
# ----------------------------------------------------------------------
class NumberedCanvas(canvas.Canvas):
    def __init__(self, *args, **kwargs):
        super(NumberedCanvas, self).__init__(*args, **kwargs)
        self._saved_page_states = []

    def showPage(self):
        self._saved_page_states.append(dict(self.__dict__))
        self._startPage()

    def save(self):
        num_pages = len(self._saved_page_states)
        for state in self._saved_page_states:
            self.__dict__.update(state)
            self.draw_page_decorations(num_pages)
            canvas.Canvas.showPage(self)
        canvas.Canvas.save(self)

    def draw_page_decorations(self, page_count):
        self.saveState()
        self.setFont("Helvetica-Bold", 8)
        self.setFillColor(colors.HexColor("#475569"))

        # Running Header on pages > 1
        if self._pageNumber > 1:
            self.drawString(54, 11 * 72 - 36, "INSY 8311 - Assignment 5 (Project): Registrar Module 2.0 - Packages")
            self.drawRightString(8.5 * 72 - 54, 11 * 72 - 36, "Ineza Daniella (ID: 26897)")
            self.setStrokeColor(colors.HexColor("#CBD5E1"))
            self.setLineWidth(0.5)
            self.line(54, 11 * 72 - 40, 8.5 * 72 - 54, 11 * 72 - 40)

        # Running Footer
        self.setFont("Helvetica", 8)
        self.drawString(54, 30, "Adventist University of Central Africa (AUCA) | Faculty of Information Technology")
        page_str = f"Page {self._pageNumber} of {page_count}"
        self.drawRightString(8.5 * 72 - 54, 30, page_str)
        self.setStrokeColor(colors.HexColor("#CBD5E1"))
        self.setLineWidth(0.5)
        self.line(54, 42, 8.5 * 72 - 54, 42)

        self.restoreState()


# ----------------------------------------------------------------------
# 2. Main PDF Generation Function
# ----------------------------------------------------------------------
def build_pdf():
    pdf_filename = "26897_Ineza_Daniella_assignment5.pdf"
    pdf_path = os.path.join(BASE_DIR, pdf_filename)
    dest_path_root = os.path.join(ROOT_DIR, pdf_filename)

    doc = SimpleDocTemplate(
        pdf_path,
        pagesize=letter,
        leftMargin=54,
        rightMargin=54,
        topMargin=54,
        bottomMargin=54
    )

    styles = getSampleStyleSheet()

    # Typography Styles
    title_style = ParagraphStyle(
        'DocTitle',
        parent=styles['Heading1'],
        fontName='Helvetica-Bold',
        fontSize=18,
        leading=22,
        textColor=colors.HexColor("#0F172A"),
        alignment=1,
        spaceAfter=4
    )

    subtitle_style = ParagraphStyle(
        'DocSubTitle',
        parent=styles['Normal'],
        fontName='Helvetica-Bold',
        fontSize=11,
        leading=15,
        textColor=colors.HexColor("#1E3A8A"),
        alignment=1,
        spaceAfter=12
    )

    meta_style = ParagraphStyle(
        'MetaStyle',
        parent=styles['Normal'],
        fontName='Helvetica',
        fontSize=9,
        leading=13,
        textColor=colors.HexColor("#334155")
    )

    h1_style = ParagraphStyle(
        'H1',
        parent=styles['Heading1'],
        fontName='Helvetica-Bold',
        fontSize=12.5,
        leading=16,
        textColor=colors.HexColor("#1E3A8A"),
        spaceBefore=10,
        spaceAfter=5,
        keepWithNext=True
    )

    h2_style = ParagraphStyle(
        'H2',
        parent=styles['Heading2'],
        fontName='Helvetica-Bold',
        fontSize=10,
        leading=13,
        textColor=colors.HexColor("#0F172A"),
        spaceBefore=7,
        spaceAfter=3,
        keepWithNext=True
    )

    body_style = ParagraphStyle(
        'Body',
        parent=styles['Normal'],
        fontName='Helvetica',
        fontSize=8.5,
        leading=12,
        textColor=colors.HexColor("#334155"),
        spaceAfter=4
    )

    qa_question_style = ParagraphStyle(
        'QAQuestion',
        parent=styles['Normal'],
        fontName='Helvetica-Bold',
        fontSize=9,
        leading=13,
        textColor=colors.HexColor("#1E293B"),
        spaceBefore=5,
        spaceAfter=2,
        keepWithNext=True
    )

    code_style = ParagraphStyle(
        'CodeStyle',
        parent=styles['Code'],
        fontName='Courier',
        fontSize=6.8,
        leading=9,
        textColor=colors.HexColor("#0F172A")
    )

    # Helper: Code Block Box
    def add_code_box(code_text):
        clean_code = code_text.strip().replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;').replace('\n', '<br/>').replace(' ', '&nbsp;')
        code_p = Paragraph(clean_code, code_style)
        t = Table([[code_p]], colWidths=[504])
        t.setStyle(TableStyle([
            ('BACKGROUND', (0,0), (-1,-1), colors.HexColor("#F8FAFC")),
            ('BOX', (0,0), (-1,-1), 0.75, colors.HexColor("#CBD5E1")),
            ('PADDING', (0,0), (-1,-1), 5),
        ]))
        return t

    # Helper: Screenshot Image Box
    def add_screenshot_box(filename, caption, max_h=230.0):
        img_path = os.path.join(SCREENSHOTS_DIR, filename)
        if not os.path.exists(img_path):
            img_path = os.path.join(ROOT_DIR, filename)

        if not os.path.exists(img_path):
            return Paragraph(f"<b>[Image {filename} not found]</b>", body_style)

        img_obj = Image(img_path)
        w = float(img_obj.imageWidth)
        h = float(img_obj.imageHeight)
        max_w = 480.0
        scale = min(max_w / w, max_h / h)
        img_obj.drawWidth = w * scale
        img_obj.drawHeight = h * scale

        cap_p = Paragraph(f"<b>Oracle SQL Developer Screenshot:</b> {caption}", qa_question_style)
        t = Table([[cap_p], [img_obj]], colWidths=[504])
        t.setStyle(TableStyle([
            ('BACKGROUND', (0,0), (-1,-1), colors.HexColor("#FFFFFF")),
            ('BOX', (0,0), (-1,-1), 0.75, colors.HexColor("#94A3B8")),
            ('PADDING', (0,0), (-1,-1), 4),
            ('ALIGN', (0,1), (-1,1), 'CENTER'),
        ]))
        return t

    elements = []

    # ==================================================================
    # COVER / HEADER
    # ==================================================================
    elements.append(Paragraph("ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)", title_style))
    elements.append(Paragraph("Department of Information Technology &bull; INSY 8311 &ndash; Database Development with PL/SQL", subtitle_style))
    elements.append(HRFlowable(width="100%", thickness=1.5, color=colors.HexColor("#1E3A8A"), spaceAfter=8))

    meta_data = [
        [
            Paragraph("<b>Student Name:</b> Ineza Daniella", meta_style),
            Paragraph("<b>Course Code:</b> INSY 8311", meta_style)
        ],
        [
            Paragraph("<b>Student ID:</b> 26897", meta_style),
            Paragraph("<b>Academic Year:</b> 2026 / 2027", meta_style)
        ],
        [
            Paragraph("<b>Assignment:</b> Assignment 5 (Project) &ndash; Registrar Module 2.0", meta_style),
            Paragraph("<b>Database Schema:</b> Oracle 21c XE (PDB: XEPDB1 / LECTURER)", meta_style)
        ],
        [
            Paragraph("<b>Dedicated Branch:</b> <code>26897_ineza_daniella_assignment5</code>", meta_style),
            Paragraph("<b>Submission Date:</b> November 2026", meta_style)
        ]
    ]

    meta_table = Table(meta_data, colWidths=[264, 240])
    meta_table.setStyle(TableStyle([
        ('BACKGROUND', (0,0), (-1,-1), colors.HexColor("#F8FAFC")),
        ('BOX', (0,0), (-1,-1), 1, colors.HexColor("#CBD5E1")),
        ('INNERGRID', (0,0), (-1,-1), 0.5, colors.HexColor("#E2E8F0")),
        ('PADDING', (0,0), (-1,-1), 4),
    ]))
    elements.append(meta_table)
    elements.append(Spacer(1, 8))

    # ==================================================================
    # SECTION 1: ARCHITECTURAL OVERVIEW
    # ==================================================================
    elements.append(Paragraph("1. Executive Summary & Package Architecture", h1_style))
    elements.append(Paragraph(
        "Registrar Module 2.0 refactors the AUCA student enrollment and grading system from disconnected standalone procedural units into four cohesive packages: "
        "<b><code>reg_constants_pkg</code></b> (global leaf specification), <b><code>reg_util_pkg</code></b> (pure utility library with overloading), "
        "<b><code>registrar_pkg</code></b> (transactional engine with encapsulated private rules and PGA state), and <b><code>report_pkg</code></b> (reporting layer with cursors).",
        body_style
    ))

    arch_data = [
        [Paragraph("<b>Package</b>", meta_style), Paragraph("<b>Scope & Core Responsibility</b>", meta_style), Paragraph("<b>Dependencies</b>", meta_style)],
        [
            Paragraph("<b><code>reg_constants_pkg</code></b>", body_style),
            Paragraph("Holds all grade boundaries, score ranges, GPA divisor, 500-level threshold, tuition rate (RWF 150,000), status literals, and audit action names. Spec only.", body_style),
            Paragraph("None (Leaf specification)", body_style)
        ],
        [
            Paragraph("<b><code>reg_util_pkg</code></b>", body_style),
            Paragraph("Pure mathematical and formatting utility functions (grade mapping, rounding, overloaded student name lookup, overloaded course seats, currency formatting). Callable in SQL.", body_style),
            Paragraph("<code>reg_constants_pkg</code>", body_style)
        ],
        [
            Paragraph("<b><code>registrar_pkg</code></b>", body_style),
            Paragraph("Core operational engine enforcing Rules R1&ndash;R9. Overloaded enrollments (by ID and Code), score recording, GPA recalculations, PGA session state, and package initialization.", body_style),
            Paragraph("<code>reg_constants_pkg</code>, <code>reg_util_pkg</code>", body_style)
        ],
        [
            Paragraph("<b><code>report_pkg</code></b>", body_style),
            Paragraph("Analytical and reporting layer providing student transcripts (cursor FOR loop) and departmental course grade distributions (explicit outer cursor + parameterized inner cursor).", body_style),
            Paragraph("<code>reg_constants_pkg</code>, <code>reg_util_pkg</code>", body_style)
        ]
    ]

    arch_table = Table(arch_data, colWidths=[110, 274, 120])
    arch_table.setStyle(TableStyle([
        ('BACKGROUND', (0,0), (-1,0), colors.HexColor("#E2E8F0")),
        ('BOX', (0,0), (-1,-1), 1, colors.HexColor("#94A3B8")),
        ('INNERGRID', (0,0), (-1,-1), 0.5, colors.HexColor("#CBD5E1")),
        ('PADDING', (0,0), (-1,-1), 3.5),
    ]))
    elements.append(arch_table)
    elements.append(Spacer(1, 10))

    # ==================================================================
    # SECTION 2: PHASE 0 - SETUP & SQL BASELINE
    # ==================================================================
    elements.append(Paragraph("2. Phase 0: Setup and SQL Baseline", h1_style))
    elements.append(Paragraph(
        "<b>Phase 0.1 Setup:</b> The script creates the audit table <code>REGISTRAR_LOG</code> and sequence <code>REGISTRAR_LOG_SEQ</code> idempotently using dynamic SQL (<code>EXECUTE IMMEDIATE</code>). If already present, the schema objects are safely retained.",
        body_style
    ))
    elements.append(add_screenshot_box("phase 0.1.PNG", "Phase 0.1 Setup & DESC of REGISTRAR_LOG Table", max_h=215.0))
    elements.append(Spacer(1, 8))

    elements.append(PageBreak())

    elements.append(Paragraph("Phase 0.2: Baseline SQL Queries", h2_style))
    elements.append(Paragraph(
        "<b>Baseline 1 (Tuition Calculation):</b> Evaluates full name, active enrollments, total credits, and tuition (credits * 150,000) for students 1001 to 1010.",
        body_style
    ))
    elements.append(add_screenshot_box("phase 0.2 q1.PNG", "Phase 0.2 Baseline 1: Tuition Calculation for Students 1001-1010", max_h=210.0))
    elements.append(Spacer(1, 8))

    elements.append(Paragraph(
        "<b>Baseline 2 (Computer Science Grade Distribution):</b> Computes counts of A, B, C, D, F scores (via CASE on score) and ungraded enrollments for all CS courses.",
        body_style
    ))
    elements.append(add_screenshot_box("phase 0.2 q2.PNG", "Phase 0.2 Baseline 2: Grade Distribution for Computer Science Courses", max_h=210.0))
    elements.append(Spacer(1, 8))

    elements.append(PageBreak())

    elements.append(Paragraph(
        "<b>Baseline 3 (Existing Schema Functions & Procedures):</b> Catalogs existing standalone objects from <code>USER_OBJECTS</code> before package migration.",
        body_style
    ))
    elements.append(add_screenshot_box("phase 0.2 q3.PNG", "Phase 0.2 Baseline 3: Current Functions & Procedures in USER_OBJECTS", max_h=210.0))
    elements.append(Spacer(1, 8))

    # ==================================================================
    # SECTION 3: PHASE 1 - REG_CONSTANTS_PKG
    # ==================================================================
    elements.append(Paragraph("3. Phase 1: Central Constants Package (reg_constants_pkg)", h1_style))
    elements.append(Paragraph(
        "<code>reg_constants_pkg</code> centralizes all immutable business parameters into a single specification with prefix <code>c_</code>. This eliminates magic numbers across the schema.",
        body_style
    ))
    elements.append(add_screenshot_box("phase 1.PNG", "Phase 1: Compilation and Validation of reg_constants_pkg Specification", max_h=200.0))
    elements.append(Spacer(1, 6))

    elements.append(Paragraph("<b>README Question 1 Analysis:</b>", qa_question_style))
    elements.append(Paragraph(
        "<b>Why this package has no body:</b> A package body is required only when the package specification declares subprograms (functions/procedures), private cursors, or an initialization block. Because <code>reg_constants_pkg</code> contains solely compile-time scalar constants, no executable code exists, making a body redundant and disallowed.<br/>"
        "<b>What would have to be recompiled if tuition changed next year:</b> Modifying <code>c_tuition_rate_per_credit</code> modifies the specification's timestamp. Oracle automatically invalidates all dependent objects recorded in <code>USER_DEPENDENCIES</code>: the package bodies of <code>reg_util_pkg</code>, <code>registrar_pkg</code>, and <code>report_pkg</code> become <code>INVALID</code> and must be recompiled.",
        body_style
    ))
    elements.append(Spacer(1, 10))

    elements.append(PageBreak())

    # ==================================================================
    # SECTION 4: PHASE 2 - REG_UTIL_PKG & OVERLOADING
    # ==================================================================
    elements.append(Paragraph("4. Phase 2: Utility Package (reg_util_pkg) and Overloading", h1_style))
    elements.append(Paragraph(
        "<code>reg_util_pkg</code> implements reusable pure helper routines. It incorporates method overloading for <code>student_name</code> (by ID or by first/last strings) and <code>seats_left</code> (by ID or by course code). All functions do not alter data and are callable directly in SQL statements.",
        body_style
    ))
    elements.append(add_screenshot_box("phase 2.PNG", "Phase 2: reg_util_pkg Compilation and Proof Query Calling All 7 Functions in SQL", max_h=230.0))
    elements.append(Spacer(1, 6))

    elements.append(Paragraph("<b>Overloading Resolution Explanation:</b>", qa_question_style))
    elements.append(Paragraph(
        "<b>How Oracle resolves the call:</b> Oracle compares the invocation parameter signature (number of parameters, parameter positions, and datatype families) against the candidate declarations. For <code>student_name</code>, version 1 takes 1 parameter (<code>NUMBER</code>), whereas version 2 takes 2 parameters (<code>VARCHAR2, VARCHAR2</code>). For <code>seats_left</code>, version 1 takes <code>NUMBER</code> and version 2 takes <code>VARCHAR2</code>. In both cases, parameter count or datatype uniquely identifies the target subprogram.<br/>"
        "<b>Why two versions taking a single NUMBER parameter would fail:</b> Parameter names are not part of signature resolution. If two subprograms have identical names and identical parameter datatypes (e.g. <code>seats_left(p_course_id NUMBER)</code> and <code>seats_left(p_dept_id NUMBER)</code>), the compiler raises <code>PLS-00305: previous subprogram with duplicate signature</code> because the calls would be ambiguous.",
        body_style
    ))
    elements.append(Spacer(1, 10))

    # ==================================================================
    # SECTION 5: PHASE 3 - REGISTRAR_PKG
    # ==================================================================
    elements.append(Paragraph("5. Phase 3: Core Registrar Package (registrar_pkg)", h1_style))
    elements.append(Paragraph(
        "<code>registrar_pkg</code> orchestrates business logic (Rules R1&ndash;R9). The specification exposes only authorized routines (<code>enroll_student</code>, <code>record_score</code>, <code>recalculate_gpa</code>, <code>print_session_summary</code>, <code>reset_session</code>). Internal routines (<code>can_enroll</code>, <code>log_action</code>) and performance counters are kept strictly private inside the package body.",
        body_style
    ))
    elements.append(add_screenshot_box("phase 3.PNG", "Phase 3: Compilation of registrar_pkg Specification and Body in SQL Developer", max_h=230.0))
    elements.append(Spacer(1, 6))

    elements.append(Paragraph("<b>README Question 2 Analysis (Initialization & Lifecycle):</b>", qa_question_style))
    elements.append(Paragraph(
        "<b>When the initialization section runs:</b> The initialization block executes <b>exactly once per user session</b> on the very first reference to any component of the package. It captures the session start time (<code>SYSTIMESTAMP</code>) and queries the active semester.<br/>"
        "<b>Observations across invocations:</b><br/>"
        "&bull; <i>First call in Session 1:</i> Package is loaded into the user's PGA; initialization displays <code>registrar_pkg loaded for Fall 2024</code>.<br/>"
        "&bull; <i>Second call in same session:</i> Reuses existing PGA memory; initialization is <b>not</b> re-executed, and counters accumulate.<br/>"
        "&bull; <i>Call in a new session:</i> A fresh PGA is allocated, resetting counters to 0, running the initialization section again, and stamping a new session start time.",
        body_style
    ))
    elements.append(Spacer(1, 10))

    elements.append(PageBreak())

    # ==================================================================
    # SECTION 6: PHASE 4 - REPORT_PKG
    # ==================================================================
    elements.append(Paragraph("6. Phase 4: Reports and Tuition Package (report_pkg)", h1_style))
    elements.append(Paragraph(
        "<code>report_pkg</code> implements tuition computation (Rule R10) and formal reports. <code>student_transcript</code> iterates over course records using a cursor <code>FOR</code> loop. <code>course_report</code> uses an explicit outer cursor (<code>OPEN</code>, <code>FETCH</code>, <code>CLOSE</code>) to process department courses, passing the course ID into a parameterized inner cursor to compute grade distributions.",
        body_style
    ))
    elements.append(add_screenshot_box("phase 4.PNG", "Phase 4: report_pkg Compilation, Tuition Verification, Transcript and CS Course Report", max_h=240.0))
    elements.append(Spacer(1, 10))

    # ==================================================================
    # SECTION 7: PHASE 5 - INTEGRATION TESTS & TEST TABLE
    # ==================================================================
    elements.append(Paragraph("7. Phase 5: Integration Test Suite (P1 to P15)", h1_style))
    elements.append(Paragraph(
        "The integration test script executes 15 end-to-end tests inside a single transaction. It verifies business rule enforcement, overloaded routines, PGA state persistence across rollback, compile-time encapsulation enforcement, and concludes with an unconditional <code>ROLLBACK</code>.",
        body_style
    ))

    test_table_data = [
        [Paragraph("<b>Test</b>", meta_style), Paragraph("<b>Routine Call</b>", meta_style), Paragraph("<b>Expected Result</b>", meta_style), Paragraph("<b>Actual Result</b>", meta_style), Paragraph("<b>Status</b>", meta_style)],
        [Paragraph("<b>P1</b>", body_style), Paragraph("<code>enroll_student(1010, 103)</code>", body_style), Paragraph("Enrolled", body_style), Paragraph("Enrolled: Jack Anderson in CS202 (Fall 2024)", body_style), Paragraph("<b>PASS</b>", body_style)],
        [Paragraph("<b>P2</b>", body_style), Paragraph("<code>enroll_student(1001, 'CS101')</code>", body_style), Paragraph("Rejected: ALREADY ENROLLED", body_style), Paragraph("Rejected: ALREADY ENROLLED", body_style), Paragraph("<b>PASS</b>", body_style)],
        [Paragraph("<b>P3</b>", body_style), Paragraph("<code>enroll_student(1016, 'CS501')</code>", body_style), Paragraph("Rejected: GPA TOO LOW", body_style), Paragraph("Rejected: GPA TOO LOW", body_style), Paragraph("<b>PASS</b>", body_style)],
        [Paragraph("<b>P4</b>", body_style), Paragraph("<code>enroll_student(1049, 104)</code>", body_style), Paragraph("Rejected: STUDENT NOT ACTIVE", body_style), Paragraph("Rejected: STUDENT NOT ACTIVE", body_style), Paragraph("<b>PASS</b>", body_style)],
        [Paragraph("<b>P5</b>", body_style), Paragraph("<code>enroll_student(1020, 'ENG101')</code>", body_style), Paragraph("Rejected: COURSE FULL", body_style), Paragraph("Rejected: COURSE FULL", body_style), Paragraph("<b>PASS</b>", body_style)],
        [Paragraph("<b>P6</b>", body_style), Paragraph("<code>enroll_student(1030, 'XX999')</code>", body_style), Paragraph("Rejected: COURSE NOT FOUND", body_style), Paragraph("Rejected: COURSE NOT FOUND", body_style), Paragraph("<b>PASS</b>", body_style)],
        [Paragraph("<b>P7</b>", body_style), Paragraph("<code>seats_left(103) & ('CS202')</code>", body_style), Paragraph("Both return 14", body_style), Paragraph("seats_left(103)=14, seats_left('CS202')=14", body_style), Paragraph("<b>PASS</b>", body_style)],
        [Paragraph("<b>P8</b>", body_style), Paragraph("<code>record_score(P1 enr, 87.3)</code>", body_style), Paragraph("Score saved: 87.5 (B)", body_style), Paragraph("Score saved: 87.5 (B)", body_style), Paragraph("<b>PASS</b>", body_style)],
        [Paragraph("<b>P9</b>", body_style), Paragraph("<code>record_score(5, 105)</code>", body_style), Paragraph("Rejected, score unchanged", body_style), Paragraph("Rejected, score unchanged", body_style), Paragraph("<b>PASS</b>", body_style)],
        [Paragraph("<b>P10</b>", body_style), Paragraph("<code>recalculate_gpa(1010)</code>", body_style), Paragraph("2.80 -> 3.05", body_style), Paragraph("2.80 -> 3.05", body_style), Paragraph("<b>PASS</b>", body_style)],
        [Paragraph("<b>P11</b>", body_style), Paragraph("<code>tuition_for_student(1001)&(1010)</code>", body_style), Paragraph("RWF 2,100,000 / RWF 1,500,000", body_style), Paragraph("RWF 2,100,000 / RWF 1,500,000", body_style), Paragraph("<b>PASS</b>", body_style)],
        [Paragraph("<b>P12</b>", body_style), Paragraph("<code>print_session_summary</code>", body_style), Paragraph("Enrolled 1, Rejected 5, Scores 1...", body_style), Paragraph("Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1", body_style), Paragraph("<b>PASS</b>", body_style)],
        [Paragraph("<b>P13</b>", body_style), Paragraph("<code>reset_session</code> + summary", body_style), Paragraph("All counters 0", body_style), Paragraph("Enrolled 0, Rejected 0, Scores saved 0, Scores rejected 0, GPA updates 0", body_style), Paragraph("<b>PASS</b>", body_style)],
        [Paragraph("<b>P14</b>", body_style), Paragraph("<code>can_enroll(1010, 103)</code>", body_style), Paragraph("Compilation error PLS-00302", body_style), Paragraph("PLS-00302: component 'CAN_ENROLL' must be declared", body_style), Paragraph("<b>PASS</b>", body_style)],
        [Paragraph("<b>P15</b>", body_style), Paragraph("Post-ROLLBACK Schema Audit", body_style), Paragraph("75 enrollments, 0 log rows", body_style), Paragraph("Total Enrollments: 75, Log Test Rows: 0", body_style), Paragraph("<b>PASS</b>", body_style)]
    ]

    t_tests = Table(test_table_data, colWidths=[32, 140, 122, 172, 38])
    t_tests.setStyle(TableStyle([
        ('BACKGROUND', (0,0), (-1,0), colors.HexColor("#1E3A8A")),
        ('TEXTCOLOR', (0,0), (-1,0), colors.white),
        ('BOX', (0,0), (-1,-1), 1, colors.HexColor("#94A3B8")),
        ('INNERGRID', (0,0), (-1,-1), 0.5, colors.HexColor("#CBD5E1")),
        ('PADDING', (0,0), (-1,-1), 3),
        ('ALIGN', (0,0), (0,-1), 'CENTER'),
        ('ALIGN', (-1,0), (-1,-1), 'CENTER'),
    ]))
    elements.append(t_tests)
    elements.append(Spacer(1, 8))

    elements.append(PageBreak())

    elements.append(Paragraph("Phase 5.1: Execution Output Screenshot", h2_style))
    elements.append(add_screenshot_box("phase 5.PNG", "Phase 5: Full Execution Output & Verification in Oracle SQL Developer", max_h=240.0))
    elements.append(Spacer(1, 8))

    elements.append(Paragraph("<b>README Question 3 Analysis (PGA State Across ROLLBACK):</b>", qa_question_style))
    elements.append(Paragraph(
        "<b>Why counters did not reset on ROLLBACK:</b> Database <code>ROLLBACK</code> operates exclusively on table segments in SGA memory and disk datafiles. Package variables (<code>g_enrolled_count</code>, etc.) reside in the client session's <b>Program Global Area (PGA)</b> memory. Because the PGA is completely outside the transactional rollback boundary, table changes revert while in-memory session telemetry persists.",
        body_style
    ))
    elements.append(Spacer(1, 5))

    elements.append(Paragraph("<b>README Question 4 Analysis (Body vs. Specification Recompilation):</b>", qa_question_style))
    elements.append(Paragraph(
        "<b>Why body changes do not invalidate callers:</b> Oracle enforces strict separation of interface (specification) and implementation (body). External callers depend solely on the published signatures in the specification. Changing internal logic inside the package body does not alter signatures; hence, dependent objects remain <code>VALID</code>.<br/>"
        "<b>Why specification changes invalidate callers:</b> Modifying the specification changes the interface contract. Callers could have outdated signatures, missing parameters, or mismatched return types. Oracle immediately invalidates all dependent objects to enforce compile-time type safety.",
        body_style
    ))
    elements.append(Spacer(1, 10))

    # ==================================================================
    # SECTION 8: PHASE 5.2 - PACKAGE MANAGEMENT
    # ==================================================================
    elements.append(Paragraph("8. Phase 5.2: DBA Package Management & Legacy Decommissioning", h1_style))
    elements.append(Paragraph(
        "The administrative script audits package inventory, maps dependencies using <code>USER_DEPENDENCIES</code>, proves body re-compilation with <code>ALTER PACKAGE registrar_pkg COMPILE BODY;</code>, confirms zero dependencies on legacy routines, and drops old standalone procedures.",
        body_style
    ))

    dba_summary_data = [
        [Paragraph("<b>Package Name</b>", meta_style), Paragraph("<b>Object Type</b>", meta_style), Paragraph("<b>Status</b>", meta_style), Paragraph("<b>Lines of Source Code</b>", meta_style)],
        [Paragraph("<code>REGISTRAR_PKG</code>", body_style), Paragraph("PACKAGE / PACKAGE BODY", body_style), Paragraph("VALID", body_style), Paragraph("8 spec / 199 body", body_style)],
        [Paragraph("<code>REG_CONSTANTS_PKG</code>", body_style), Paragraph("PACKAGE", body_style), Paragraph("VALID", body_style), Paragraph("31 spec (No body)", body_style)],
        [Paragraph("<code>REG_UTIL_PKG</code>", body_style), Paragraph("PACKAGE / PACKAGE BODY", body_style), Paragraph("VALID", body_style), Paragraph("9 spec / 97 body", body_style)],
        [Paragraph("<code>REPORT_PKG</code>", body_style), Paragraph("PACKAGE / PACKAGE BODY", body_style), Paragraph("VALID", body_style), Paragraph("6 spec / 134 body", body_style)],
    ]
    t_dba = Table(dba_summary_data, colWidths=[130, 160, 84, 130])
    t_dba.setStyle(TableStyle([
        ('BACKGROUND', (0,0), (-1,0), colors.HexColor("#E2E8F0")),
        ('BOX', (0,0), (-1,-1), 1, colors.HexColor("#94A3B8")),
        ('INNERGRID', (0,0), (-1,-1), 0.5, colors.HexColor("#CBD5E1")),
        ('PADDING', (0,0), (-1,-1), 3),
        ('ALIGN', (2,1), (2,-1), 'CENTER'),
        ('ALIGN', (3,1), (3,-1), 'CENTER'),
    ]))
    elements.append(t_dba)
    elements.append(Spacer(1, 8))

    elements.append(Paragraph("<b>Legacy Routine Retirement Summary:</b> Verified via <code>USER_DEPENDENCIES</code> that no package depends on legacy procedures. Successfully retired: <code>PROC_COURSE_STUDENTS</code>, <code>PROC_EMPLOYEE_CATEGORY</code>, <code>PROC_EVEN_ODD</code>, <code>PROC_GREETINGS</code>. The schema is now 100% packaged.", body_style))
    elements.append(Spacer(1, 10))

    # ==================================================================
    # SECTION 9: LESSONS LEARNED & ACADEMIC INTEGRITY
    # ==================================================================
    elements.append(Paragraph("9. Lessons Learned & Academic Integrity Declaration", h1_style))
    elements.append(Paragraph(
        "<b>Key Lessons Learned:</b><br/>"
        "1. <i>PGA Memory vs. SGA Transaction Recovery:</i> Mastered session-level state persistence that outlives database rollbacks, providing lightning-fast operational metrics without disk writes.<br/>"
        "2. <i>Signature Disambiguation in Overloading:</i> Learned how the PL/SQL compiler resolves subprograms by parameter arity and type families, and why parameter names alone cannot overload duplicate signatures.<br/>"
        "3. <i>Robust Encapsulation:</i> Proved that omitting internal routines (<code>can_enroll</code>, <code>log_action</code>) from the package specification strictly prevents external callers from circumventing validation pipelines.<br/>"
        "4. <i>Schema Cleanliness:</i> Transitioning from 12 scattered standalone objects to 4 structured packages dramatically simplifies maintainability, security, and administrative oversight.",
        body_style
    ))
    elements.append(Spacer(1, 8))

    integrity_text = (
        "<b>Academic Integrity Declaration:</b><br/>"
        "I hereby declare that all SQL queries, PL/SQL package specifications, package bodies, and integration test blocks "
        "presented in this report were independently authored, compiled, executed, and verified by me against my Oracle Database 21c XE "
        "instance (PDB: XEPDB1, User: LECTURER). The screenshots and outputs documented herein accurately reflect the actual execution results "
        "of the canonical course database.<br/><br/>"
        "<b>Student Name:</b> Ineza Daniella &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp; "
        "<b>Student ID:</b> 26897 &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp; "
        "<b>Signature:</b> <i>Ineza Daniella</i> &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp; "
        "<b>Date:</b> 15th November 2026"
    )

    t_integrity = Table([[Paragraph(integrity_text, body_style)]], colWidths=[504])
    t_integrity.setStyle(TableStyle([
        ('BACKGROUND', (0,0), (-1,-1), colors.HexColor("#EFF6FF")),
        ('BOX', (0,0), (-1,-1), 1, colors.HexColor("#3B82F6")),
        ('PADDING', (0,0), (-1,-1), 6),
    ]))
    elements.append(t_integrity)

    # Build Document with NumberedCanvas
    doc.build(elements, canvasmaker=NumberedCanvas)
    print(f"Report compiled successfully: {pdf_path}")

    # Copy to root workspace
    import shutil
    shutil.copy2(pdf_path, dest_path_root)
    print(f"Report copied to workspace root: {dest_path_root}")

if __name__ == "__main__":
    build_pdf()
