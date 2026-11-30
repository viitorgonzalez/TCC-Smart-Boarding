package com.smartboarding.smartboarding_api.infrastructure.web.report;

import com.smartboarding.smartboarding_api.domain.report.port.in.FindStudentReportsUseCase;
import com.smartboarding.smartboarding_api.domain.user.entity.User;
import com.smartboarding.smartboarding_api.domain.user.port.out.UserRepositoryPort;
import com.smartboarding.smartboarding_api.infrastructure.web.report.dto.StudentReportDetailResponse;
import com.smartboarding.smartboarding_api.infrastructure.web.report.dto.StudentReportSummaryResponse;
import com.smartboarding.smartboarding_api.shared.exception.UnauthorizedException;
import com.smartboarding.smartboarding_api.shared.web.ApiResponse;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

/// Relatórios do aluno (RF16): últimos 7 dias das rotas de que ele é membro.
/// Separado de `/api/reports`, que é do admin e traz o histórico completo.
@RestController
@RequestMapping("/api/me/reports")
public class StudentReportController {

    private final FindStudentReportsUseCase findStudentReportsUseCase;
    private final StudentReportAssembler assembler;
    private final UserRepositoryPort userRepository;

    public StudentReportController(FindStudentReportsUseCase findStudentReportsUseCase,
                                   StudentReportAssembler assembler,
                                   UserRepositoryPort userRepository) {
        this.findStudentReportsUseCase = findStudentReportsUseCase;
        this.assembler = assembler;
        this.userRepository = userRepository;
    }

    @GetMapping
    public ResponseEntity<ApiResponse<List<StudentReportSummaryResponse>>> list(Authentication auth) {
        var reports = findStudentReportsUseCase.recentFor(userId(auth)).stream()
                .map(assembler::summary)
                .toList();
        return ResponseEntity.ok(ApiResponse.data(reports));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<StudentReportDetailResponse>> detail(@PathVariable UUID id,
                                                                           Authentication auth) {
        var report = findStudentReportsUseCase.recentById(userId(auth), id);
        return ResponseEntity.ok(ApiResponse.data(assembler.detail(report)));
    }

    private UUID userId(Authentication auth) {
        return userRepository.findByEmail(auth.getName())
                .map(User::getId)
                .orElseThrow(() -> new UnauthorizedException("Usuário autenticado não encontrado."));
    }
}
