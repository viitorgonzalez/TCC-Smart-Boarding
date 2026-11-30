package com.smartboarding.smartboarding_api.domain.report.port.in;

import com.smartboarding.smartboarding_api.domain.report.entity.Report;

import java.util.List;
import java.util.UUID;

/// Relatórios que o aluno pode ver (RF16): só das rotas de que ele é membro
/// hoje e só de listas dos últimos 7 dias, contando hoje.
public interface FindStudentReportsUseCase {
    List<Report> recentFor(UUID userId);

    /// Fora da janela, de rota que não é dele ou inexistente: o mesmo 404.
    Report recentById(UUID userId, UUID reportId);
}
