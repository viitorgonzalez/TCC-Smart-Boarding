package com.smartboarding.smartboarding_api.infrastructure.persistence.report;

import com.smartboarding.smartboarding_api.domain.report.entity.Report;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDate;
import java.util.Collection;
import java.util.List;

import java.util.Optional;
import java.util.UUID;

public interface ReportJpaRepository extends JpaRepository<Report, UUID> {
    Optional<Report> findByDailyList_Id(UUID dailyListId);

    // join fetch: o DTO do aluno lê lista e rota de cada relatório (evita N+1).
    @Query("""
            select r from Report r
              join fetch r.dailyList l
              join fetch l.route rt
             where rt.id in :routeIds and l.date >= :from
             order by l.date desc, rt.name asc
            """)
    List<Report> findRecentByRoutes(@Param("routeIds") Collection<UUID> routeIds,
                                    @Param("from") LocalDate from);
}
