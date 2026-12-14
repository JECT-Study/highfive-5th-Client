import { createBrowserRouter, Navigate, type RouteObject } from 'react-router';
import { NoticeListPage } from '../features/notices/pages/NoticeListPage';
import { MyTicketPage } from '../features/tickets/pages/MyTicketPage';
import { TicketApplyPage } from '../features/tickets/pages/TicketApplyPage';
import { TicketCompletePage } from '../features/tickets/pages/TicketCompletePage';
import { TicketConcertPage } from '../features/tickets/pages/TicketConcertPage';
import { NotFoundPage } from './NotFoundPage';
import { routes } from './routes';

export const appRoutes: RouteObject[] = [
  { path: routes.home, element: <Navigate to={routes.notices} replace /> },
  { path: routes.notices, element: <NoticeListPage /> },
  { path: routes.ticketPage, element: <TicketConcertPage /> },
  { path: routes.ticketApply, element: <TicketApplyPage /> },
  { path: routes.ticketComplete, element: <TicketCompletePage /> },
  { path: routes.myTicket, element: <MyTicketPage /> },
  { path: routes.notFound, element: <NotFoundPage /> },
];

export const router = createBrowserRouter(appRoutes);
